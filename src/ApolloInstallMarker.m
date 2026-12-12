#import "ApolloInstallMarker.h"
#import "UserDefaultConstants.h"

NSString *const ApolloInstallMarkerGlassBuildKey = @"glassBuild";
NSString *const ApolloInstallMarkerGlassRuntimeKey = @"glassRuntime";
NSString *const ApolloInstallMarkerVersionKey = @"version";

BOOL ApolloInstallMarkerRecord(NSUserDefaults *defaults, BOOL glassBuild, BOOL glassRuntime, NSString *version) {
    NSDictionary *marker = @{
        ApolloInstallMarkerGlassBuildKey: @(glassBuild),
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
