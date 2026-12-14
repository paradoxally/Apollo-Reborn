#import <Foundation/Foundation.h>
#import "ApolloInstallMarker.h"
#import "UserDefaultConstants.h"

static const uint32_t kGlassSDK = 0x001B0100;   // patch.sh --liquid-glass stamps SDK 27.1
static const uint32_t kClassicSDK = 0x00100200; // the classic IPA links SDK 16.2

static int sFailures = 0;
static int sChecks = 0;

#define CHECK(cond, ...) do { \
    sChecks++; \
    if (!(cond)) { sFailures++; fprintf(stderr, "FAIL %s:%d: %s\n", __FILE__, __LINE__, [NSString stringWithFormat:__VA_ARGS__].UTF8String); } \
} while (0)

static NSDictionary *StoredMarker(NSUserDefaults *defaults) {
    return [defaults objectForKey:UDKeyInstalledBuildMarker];
}

static void TestRecordWritesOnlyOnChange(NSUserDefaults *defaults) {
    CHECK(ApolloInstallMarkerRecord(defaults, kGlassSDK, YES, @"v4.7.0"), @"first launch writes the marker");
    NSDictionary *marker = StoredMarker(defaults);
    CHECK([marker[ApolloInstallMarkerGlassBuildKey] isEqual:@YES], @"glass build recorded, got %@", marker);
    CHECK([marker[ApolloInstallMarkerGlassRuntimeKey] isEqual:@YES], @"glass runtime recorded, got %@", marker);
    CHECK([marker[ApolloInstallMarkerVersionKey] isEqual:@"v4.7.0"], @"version recorded, got %@", marker);

    CHECK(!ApolloInstallMarkerRecord(defaults, kGlassSDK, YES, @"v4.7.0"), @"unchanged relaunch writes nothing");

    CHECK(ApolloInstallMarkerRecord(defaults, kClassicSDK, YES, @"v4.7.0"), @"switching to the classic IPA writes");
    CHECK([StoredMarker(defaults)[ApolloInstallMarkerGlassBuildKey] isEqual:@NO], @"classic overwrites glass (last run, not sticky)");
    CHECK(!ApolloInstallMarkerRecord(defaults, kClassicSDK, YES, @"v4.7.0"), @"unchanged classic relaunch writes nothing");

    CHECK(ApolloInstallMarkerRecord(defaults, kGlassSDK, YES, @"v4.7.0"), @"switching back to the glass IPA writes");
    CHECK([StoredMarker(defaults)[ApolloInstallMarkerGlassBuildKey] isEqual:@YES], @"glass overwrites classic");

    CHECK(ApolloInstallMarkerRecord(defaults, kGlassSDK, NO, @"v4.7.0"), @"runtime change writes");
    CHECK(ApolloInstallMarkerRecord(defaults, kGlassSDK, NO, @"v4.7.1"), @"version change writes");
    CHECK([StoredMarker(defaults)[ApolloInstallMarkerVersionKey] isEqual:@"v4.7.1"], @"new version stored");
}

static void TestUnreadableSDKWritesNothing(NSUserDefaults *defaults) {
    [defaults removeObjectForKey:UDKeyInstalledBuildMarker];
    CHECK(!ApolloInstallMarkerRecord(defaults, 0, YES, @"v4.7.0"), @"an unreadable SDK records nothing");
    CHECK(StoredMarker(defaults) == nil, @"no classic marker invented from SDK 0");

    CHECK(ApolloInstallMarkerRecord(defaults, kGlassSDK, YES, @"v4.7.0"), @"glass recorded");
    CHECK(ApolloInstallMarkerRecord(defaults, 0, YES, @"v4.7.0"), @"a later unreadable SDK removes the earlier marker");
    CHECK(StoredMarker(defaults) == nil, @"no earlier launch's marker describes this one, got %@", StoredMarker(defaults));
    CHECK(ApolloInstallMarkerRecord(defaults, kClassicSDK, YES, @"v4.7.0"), @"classic recorded");
    CHECK(ApolloInstallMarkerRecord(defaults, 0, YES, @"v4.7.0"), @"an unreadable SDK removes a classic marker too");
    CHECK(StoredMarker(defaults) == nil, @"stale classic marker removed");
    CHECK(!ApolloInstallMarkerRecord(defaults, 0, YES, @"v4.7.0"), @"nothing left to remove writes nothing");
    CHECK(ApolloInstallMarkerRecord(defaults, 0x00130000, NO, @"v4.7.0"), @"SDK 19 glass patch on an older OS records");
    CHECK([StoredMarker(defaults)[ApolloInstallMarkerGlassBuildKey] isEqual:@YES], @"SDK 19 is a glass build even without a glass runtime");
}

static void TestRecordReplacesMalformedValues(NSUserDefaults *defaults) {
    [defaults setObject:@"classic" forKey:UDKeyInstalledBuildMarker];
    CHECK(ApolloInstallMarkerRecord(defaults, kClassicSDK, NO, @"v4.7.0"), @"a string marker is replaced");
    CHECK([StoredMarker(defaults) isKindOfClass:NSDictionary.class], @"marker is a dictionary again");

    [defaults setObject:@{ ApolloInstallMarkerGlassBuildKey: @NO, ApolloInstallMarkerGlassRuntimeKey: @NO,
                           ApolloInstallMarkerVersionKey: @"v4.7.0", @"extra": @1 }
                 forKey:UDKeyInstalledBuildMarker];
    CHECK(ApolloInstallMarkerRecord(defaults, kClassicSDK, NO, @"v4.7.0"), @"a marker with extra fields is rewritten");
    CHECK(StoredMarker(defaults)[@"extra"] == nil, @"extra field removed");

    [defaults setObject:@{ ApolloInstallMarkerGlassBuildKey: @NO } forKey:UDKeyInstalledBuildMarker];
    CHECK(ApolloInstallMarkerRecord(defaults, kClassicSDK, NO, @"v4.7.0"), @"a marker missing fields is rewritten");
}

static void TestStripped(void) {
    NSDictionary *prefs = @{ UDKeyInstalledBuildMarker: @{ ApolloInstallMarkerGlassBuildKey: @NO },
                             UDKeyLiquidGlassEnabled: @NO, @"Other": @"value" };
    NSDictionary *stripped = ApolloInstallMarkerStripped(prefs);
    CHECK(stripped[UDKeyInstalledBuildMarker] == nil, @"backup snapshot drops the marker");
    CHECK([stripped[UDKeyLiquidGlassEnabled] isEqual:@NO], @"the Liquid Glass setting stays in backups");
    CHECK([stripped[@"Other"] isEqual:@"value"] && stripped.count == 2, @"other keys untouched, got %@", stripped);

    NSDictionary *plain = @{ @"Other": @"value" };
    CHECK([ApolloInstallMarkerStripped(plain) isEqualToDictionary:plain], @"preferences without a marker pass through");
}

static void ResetMigrationState(NSUserDefaults *defaults) {
    [defaults removeObjectForKey:UDKeyInstalledBuildMarker];
    [defaults removeObjectForKey:UDKeyLiquidGlassEnabled];
}

static void TestClassicMigration(NSUserDefaults *defaults) {
    ResetMigrationState(defaults);
    CHECK(ApolloInstallMarkerRecord(defaults, kClassicSDK, YES, @"v4.7.0"), @"4.7.0 classic IPA records its marker");
    CHECK(ApolloInstallMarkerApplyClassicMigration(defaults, kGlassSDK), @"a classic install updated to a glass IPA is migrated");
    CHECK([defaults objectForKey:UDKeyLiquidGlassEnabled] != nil && ![defaults boolForKey:UDKeyLiquidGlassEnabled],
          @"Liquid Glass saved off, got %@", [defaults objectForKey:UDKeyLiquidGlassEnabled]);
    CHECK(ApolloInstallMarkerRecord(defaults, kGlassSDK, YES, @"v4.8.0"), @"4.8.0 then records a glass marker");
    [defaults setBool:YES forKey:UDKeyLiquidGlassEnabled];
    CHECK(!ApolloInstallMarkerApplyClassicMigration(defaults, kGlassSDK), @"it runs once: turning glass back on sticks");
    CHECK([defaults boolForKey:UDKeyLiquidGlassEnabled], @"the user's later choice is kept");

    ResetMigrationState(defaults);
    ApolloInstallMarkerRecord(defaults, kClassicSDK, NO, @"v4.7.0");
    CHECK(!ApolloInstallMarkerApplyClassicMigration(defaults, kGlassSDK), @"a classic install last opened below iOS 26 never chose classic over glass: untouched");
    CHECK([defaults objectForKey:UDKeyLiquidGlassEnabled] == nil, @"nothing saved for a classic install below iOS 26");

    // Opened 4.7.0 below iOS 26, updated the OS, opened 4.7.0 again: the marker
    // now says iOS 26, so the classic choice counts.
    ResetMigrationState(defaults);
    ApolloInstallMarkerRecord(defaults, kClassicSDK, NO, @"v4.7.0");
    ApolloInstallMarkerRecord(defaults, kClassicSDK, YES, @"v4.7.0");
    CHECK(ApolloInstallMarkerApplyClassicMigration(defaults, kGlassSDK), @"a classic install reopened on iOS 26 is migrated");

    // Classic 4.7.0, then the glass 4.7.0 IPA on purpose, then 4.8.0. No 4.7.0
    // build runs the migration; the glass 4.7.0 launch only records its marker.
    ResetMigrationState(defaults);
    ApolloInstallMarkerRecord(defaults, kClassicSDK, YES, @"v4.7.0");
    ApolloInstallMarkerRecord(defaults, kGlassSDK, YES, @"v4.7.0");
    CHECK(!ApolloInstallMarkerApplyClassicMigration(defaults, kGlassSDK), @"moving to the glass 4.7.0 IPA first keeps glass on in 4.8.0");
    CHECK([defaults objectForKey:UDKeyLiquidGlassEnabled] == nil, @"nothing saved after a deliberate glass install");
}

static void TestClassicMigrationSkips(NSUserDefaults *defaults) {
    ResetMigrationState(defaults);
    CHECK(!ApolloInstallMarkerApplyClassicMigration(defaults, kGlassSDK), @"no marker (skipped 4.7.0, or a fresh install): untouched");
    CHECK([defaults objectForKey:UDKeyLiquidGlassEnabled] == nil, @"nothing saved without a marker");

    ResetMigrationState(defaults);
    ApolloInstallMarkerRecord(defaults, kGlassSDK, YES, @"v4.7.0");
    CHECK(!ApolloInstallMarkerApplyClassicMigration(defaults, kGlassSDK), @"a glass install stays on glass");
    CHECK([defaults objectForKey:UDKeyLiquidGlassEnabled] == nil, @"nothing saved for a glass install");

    ResetMigrationState(defaults);
    ApolloInstallMarkerRecord(defaults, kClassicSDK, YES, @"v4.7.0");
    [defaults setBool:YES forKey:UDKeyLiquidGlassEnabled];
    CHECK(!ApolloInstallMarkerApplyClassicMigration(defaults, kGlassSDK), @"a saved choice (YES) is never overridden");
    CHECK([defaults boolForKey:UDKeyLiquidGlassEnabled], @"saved YES kept");

    ResetMigrationState(defaults);
    ApolloInstallMarkerRecord(defaults, kClassicSDK, YES, @"v4.7.0");
    [defaults setBool:NO forKey:UDKeyLiquidGlassEnabled];
    CHECK(!ApolloInstallMarkerApplyClassicMigration(defaults, kGlassSDK), @"a saved NO needs no write");

    ResetMigrationState(defaults);
    ApolloInstallMarkerRecord(defaults, kClassicSDK, YES, @"v4.7.0");
    CHECK(!ApolloInstallMarkerApplyClassicMigration(defaults, kClassicSDK), @"still on a classic IPA: nothing to migrate");
    CHECK(!ApolloInstallMarkerApplyClassicMigration(defaults, 0), @"an unreadable SDK migrates nothing");
    CHECK([defaults objectForKey:UDKeyLiquidGlassEnabled] == nil, @"nothing saved for classic or unreadable binaries");

    ResetMigrationState(defaults);
    [defaults setObject:@"classic" forKey:UDKeyInstalledBuildMarker];
    CHECK(!ApolloInstallMarkerApplyClassicMigration(defaults, kGlassSDK), @"a malformed marker is not trusted");
    [defaults setObject:@{ ApolloInstallMarkerVersionKey: @"v4.7.0" } forKey:UDKeyInstalledBuildMarker];
    CHECK(!ApolloInstallMarkerApplyClassicMigration(defaults, kGlassSDK), @"a marker without glassBuild is not trusted");
    [defaults setObject:@{ ApolloInstallMarkerGlassBuildKey: @"NO" } forKey:UDKeyInstalledBuildMarker];
    CHECK(!ApolloInstallMarkerApplyClassicMigration(defaults, kGlassSDK), @"a non-number glassBuild is not trusted");
    [defaults setObject:@{ ApolloInstallMarkerGlassBuildKey: @NO } forKey:UDKeyInstalledBuildMarker];
    CHECK(!ApolloInstallMarkerApplyClassicMigration(defaults, kGlassSDK), @"a marker without glassRuntime is not trusted");
    [defaults setObject:@{ ApolloInstallMarkerGlassBuildKey: @NO, ApolloInstallMarkerGlassRuntimeKey: @"YES" } forKey:UDKeyInstalledBuildMarker];
    CHECK(!ApolloInstallMarkerApplyClassicMigration(defaults, kGlassSDK), @"a non-number glassRuntime is not trusted");
    CHECK([defaults objectForKey:UDKeyLiquidGlassEnabled] == nil, @"nothing saved from malformed markers");
}

int main(void) {
    @autoreleasepool {
        NSString *suite = [NSString stringWithFormat:@"apollo.install-marker-tests.%@", NSUUID.UUID.UUIDString];
        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:suite];
        TestRecordWritesOnlyOnChange(defaults);
        TestUnreadableSDKWritesNothing(defaults);
        TestRecordReplacesMalformedValues(defaults);
        TestStripped();
        TestClassicMigration(defaults);
        TestClassicMigrationSkips(defaults);
        [defaults removePersistentDomainForName:suite];
        if (sFailures) {
            fprintf(stderr, "%d of %d install marker checks failed\n", sFailures, sChecks);
            return 1;
        }
        printf("PASS: %d install marker checks\n", sChecks);
    }
    return 0;
}
