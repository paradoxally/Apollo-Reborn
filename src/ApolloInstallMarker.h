// Records which Apollo binary ran last on this install (classic or Liquid
// Glass IPA), so a later build that ships only Liquid Glass IPAs can keep a
// classic user on the classic interface. Foundation-only so
// tests/run_install_marker_tests.sh can compile it on the host.
//
// UDKeyInstalledBuildMarker holds a dictionary:
//   glassBuild   (BOOL)   the main binary is linked against SDK 19+ (a Liquid Glass IPA), whatever the OS
//   glassRuntime (BOOL)   the OS provides Liquid Glass (iOS 26+)
//   version      (string) TWEAK_VERSION of the build that wrote it, e.g. "v4.7.0"

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

extern NSString *const ApolloInstallMarkerGlassBuildKey;
extern NSString *const ApolloInstallMarkerGlassRuntimeKey;
extern NSString *const ApolloInstallMarkerVersionKey;

// Overwrites the marker with this launch's values. Writes only when the stored
// marker is missing, malformed or different; returns whether it wrote. An
// unreadable SDK (0) removes the marker: 0 would read as a classic IPA, and an
// earlier launch's marker may describe a different IPA than this one.
BOOL ApolloInstallMarkerRecord(NSUserDefaults *defaults, uint32_t linkedSDKVersion, BOOL glassRuntime, NSString *version);

// A copy of a preferences snapshot without the marker. The marker describes the
// binary on the device that wrote it, so it must never travel in a backup.
NSDictionary *ApolloInstallMarkerStripped(NSDictionary *preferences);

NS_ASSUME_NONNULL_END
