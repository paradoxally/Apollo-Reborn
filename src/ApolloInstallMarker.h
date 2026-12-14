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

// Saves Liquid Glass off once when the binary that ran last was a classic IPA
// on an OS with Liquid Glass (iOS 26+), this one is a Liquid Glass IPA, and the
// Liquid Glass setting was never saved. Below iOS 26 the classic and glass IPAs
// looked the same, so a classic IPA there was not a choice of the classic look.
// Classic builds never write that setting, so an unsaved one means the user
// never chose. No version check is needed: only classic IPAs write a classic
// marker, the last of them is 4.7.0, and no 4.7.0 build runs this, so a launch
// of any 4.7.0 Liquid Glass IPA replaces the marker before it can count.
// Call before registerDefaults: a registered default counts as
// saved to objectForKey:. Call before ApolloInstallMarkerRecord too, which
// overwrites the previous run's marker. Returns whether it saved.
BOOL ApolloInstallMarkerApplyClassicMigration(NSUserDefaults *defaults, uint32_t linkedSDKVersion);

// A copy of a preferences snapshot without the marker. The marker describes the
// binary on the device that wrote it, so it must never travel in a backup.
NSDictionary *ApolloInstallMarkerStripped(NSDictionary *preferences);

NS_ASSUME_NONNULL_END
