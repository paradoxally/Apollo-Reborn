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

BOOL ApolloInstallMarkerApplyClassicMigration(NSUserDefaults *defaults, uint32_t linkedSDKVersion) {
    if (linkedSDKVersion == 0 || !ApolloSDKIsLiquidGlassBuild(linkedSDKVersion)) return NO;
    if ([defaults objectForKey:UDKeyLiquidGlassEnabled]) return NO;
    id marker = [defaults objectForKey:UDKeyInstalledBuildMarker];
    if (![marker isKindOfClass:NSDictionary.class]) return NO;
    id glassBuild = ((NSDictionary *)marker)[ApolloInstallMarkerGlassBuildKey];
    if (![glassBuild isKindOfClass:NSNumber.class] || [glassBuild boolValue]) return NO;
    id glassRuntime = ((NSDictionary *)marker)[ApolloInstallMarkerGlassRuntimeKey];
    if (![glassRuntime isKindOfClass:NSNumber.class] || ![glassRuntime boolValue]) return NO;
    [defaults setBool:NO forKey:UDKeyLiquidGlassEnabled];
    return YES;
}

NSDictionary *ApolloInstallMarkerStripped(NSDictionary *preferences) {
    if (!preferences[UDKeyInstalledBuildMarker]) return preferences;
    NSMutableDictionary *stripped = [preferences mutableCopy];
    [stripped removeObjectForKey:UDKeyInstalledBuildMarker];
    return [stripped copy];
}
