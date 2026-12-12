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

int main(void) {
    @autoreleasepool {
        NSString *suite = [NSString stringWithFormat:@"apollo.install-marker-tests.%@", NSUUID.UUID.UUIDString];
        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:suite];
        TestRecordWritesOnlyOnChange(defaults);
        TestUnreadableSDKWritesNothing(defaults);
        TestRecordReplacesMalformedValues(defaults);
        TestStripped();
        [defaults removePersistentDomainForName:suite];
        if (sFailures) {
            fprintf(stderr, "%d of %d install marker checks failed\n", sFailures, sChecks);
            return 1;
        }
        printf("PASS: %d install marker checks\n", sChecks);
    }
    return 0;
}
