#import "ApolloInstallMarker.h"
#import "ApolloExecutableSDK.h"
#import "UserDefaultConstants.h"

NSString *const ApolloInstallMarkerGlassBuildKey = @"glassBuild";
NSString *const ApolloInstallMarkerGlassRuntimeKey = @"glassRuntime";
NSString *const ApolloInstallMarkerVersionKey = @"version";

BOOL ApolloInstallMarkerRecord(NSUserDefaults *defaults, uint32_t linkedSDKVersion, BOOL glassRuntime, NSString *version) {
    if (linkedSDKVersion == 0) {
        if (![defaults objectForKey:UDKeyInstalledBuildMarker]) return NO;
        [defaults removeObjectForKey:UDKeyInstalledBuildMarker];
        return YES;
    }
    NSDictionary *marker = @{
        ApolloInstallMarkerGlassBuildKey: @(ApolloSDKIsLiquidGlassBuild(linkedSDKVersion)),
        ApolloInstallMarkerGlassRuntimeKey: @(glassRuntime),
        ApolloInstallMarkerVersionKey: version,
    };
    if ([[defaults dictionaryForKey:UDKeyInstalledBuildMarker] isEqualToDictionary:marker]) return NO;
    [defaults setObject:marker forKey:UDKeyInstalledBuildMarker];
    return YES;
}

NSDictionary *ApolloInstallMarkerStripped(NSDictionary *preferences) {
    if (!preferences[UDKeyInstalledBuildMarker]) return preferences;
    NSMutableDictionary *stripped = [preferences mutableCopy];
    [stripped removeObjectForKey:UDKeyInstalledBuildMarker];
    return [stripped copy];
}
