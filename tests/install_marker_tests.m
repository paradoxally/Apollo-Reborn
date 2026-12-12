#import <Foundation/Foundation.h>
#import "ApolloInstallMarker.h"
#import "UserDefaultConstants.h"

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
    CHECK(ApolloInstallMarkerRecord(defaults, YES, YES, @"v4.7.0"), @"first launch writes the marker");
    NSDictionary *marker = StoredMarker(defaults);
    CHECK([marker[ApolloInstallMarkerGlassBuildKey] isEqual:@YES], @"glass build recorded, got %@", marker);
    CHECK([marker[ApolloInstallMarkerGlassRuntimeKey] isEqual:@YES], @"glass runtime recorded, got %@", marker);
    CHECK([marker[ApolloInstallMarkerVersionKey] isEqual:@"v4.7.0"], @"version recorded, got %@", marker);

    CHECK(!ApolloInstallMarkerRecord(defaults, YES, YES, @"v4.7.0"), @"unchanged relaunch writes nothing");

    CHECK(ApolloInstallMarkerRecord(defaults, NO, YES, @"v4.7.0"), @"switching to the classic IPA writes");
    CHECK([StoredMarker(defaults)[ApolloInstallMarkerGlassBuildKey] isEqual:@NO], @"classic overwrites glass (last run, not sticky)");
    CHECK(!ApolloInstallMarkerRecord(defaults, NO, YES, @"v4.7.0"), @"unchanged classic relaunch writes nothing");

    CHECK(ApolloInstallMarkerRecord(defaults, YES, YES, @"v4.7.0"), @"switching back to the glass IPA writes");
    CHECK([StoredMarker(defaults)[ApolloInstallMarkerGlassBuildKey] isEqual:@YES], @"glass overwrites classic");

    CHECK(ApolloInstallMarkerRecord(defaults, YES, NO, @"v4.7.0"), @"runtime change writes");
    CHECK(ApolloInstallMarkerRecord(defaults, YES, NO, @"v4.7.1"), @"version change writes");
    CHECK([StoredMarker(defaults)[ApolloInstallMarkerVersionKey] isEqual:@"v4.7.1"], @"new version stored");
}

static void TestRecordReplacesMalformedValues(NSUserDefaults *defaults) {
    [defaults setObject:@"classic" forKey:UDKeyInstalledBuildMarker];
    CHECK(ApolloInstallMarkerRecord(defaults, NO, NO, @"v4.7.0"), @"a string marker is replaced");
    CHECK([StoredMarker(defaults) isKindOfClass:NSDictionary.class], @"marker is a dictionary again");

    [defaults setObject:@{ ApolloInstallMarkerGlassBuildKey: @NO, ApolloInstallMarkerGlassRuntimeKey: @NO,
                           ApolloInstallMarkerVersionKey: @"v4.7.0", @"extra": @1 }
                 forKey:UDKeyInstalledBuildMarker];
    CHECK(ApolloInstallMarkerRecord(defaults, NO, NO, @"v4.7.0"), @"a marker with extra fields is rewritten");
    CHECK(StoredMarker(defaults)[@"extra"] == nil, @"extra field removed");

    [defaults setObject:@{ ApolloInstallMarkerGlassBuildKey: @NO } forKey:UDKeyInstalledBuildMarker];
    CHECK(ApolloInstallMarkerRecord(defaults, NO, NO, @"v4.7.0"), @"a marker missing fields is rewritten");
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
