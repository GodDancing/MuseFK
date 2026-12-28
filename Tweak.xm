#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <substrate.h>
#import <dlfcn.h>
#import <string.h>
#import <sys/sysctl.h>
#import <sys/utsname.h>

static NSString *const kSpoofedVersionString = @"26.2";
static NSString *const kSpoofedBuildVersion = @"23C55";
static const char *const kSpoofedVersionCStr = "26.2";
static const char *const kSpoofedBuildCStr = "23C55";
static const char *const kSpoofedReleaseCStr = "25.2.0";
static const NSInteger kSpoofedMajor = 26;
static const NSInteger kSpoofedMinor = 2;
static const NSInteger kSpoofedPatch = 0;

static BOOL isSystemVersionPlistPath(NSString *path) {
    return path != nil && [path isEqualToString:@"/System/Library/CoreServices/SystemVersion.plist"];
}

static NSDictionary *spoofedSystemVersionDict(NSDictionary *origDict) {
    if (!origDict || ![origDict isKindOfClass:[NSDictionary class]]) {
        return origDict;
    }
    NSMutableDictionary *mutableDict = [origDict mutableCopy];
    mutableDict[@"ProductVersion"] = kSpoofedVersionString;
    mutableDict[@"ProductBuildVersion"] = kSpoofedBuildVersion;
    return [mutableDict copy];
}

static int fillSysctlString(const char *value, void *oldp, size_t *oldlenp) {
    size_t needed = strlen(value) + 1;
    if (oldlenp == NULL) {
        return -1;
    }
    if (oldp == NULL) {
        *oldlenp = needed;
        return 0;
    }
    if (*oldlenp < needed) {
        *oldlenp = needed;
        return -1;
    }
    memcpy(oldp, value, needed);
    *oldlenp = needed;
    return 0;
}

static int (*orig_sysctlbyname)(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen);
static int hook_sysctlbyname(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    if (name != NULL && newp == NULL) {
        if (strcmp(name, "kern.osproductversion") == 0) {
            return fillSysctlString(kSpoofedVersionCStr, oldp, oldlenp);
        }
        if (strcmp(name, "kern.osversion") == 0) {
            return fillSysctlString(kSpoofedBuildCStr, oldp, oldlenp);
        }
        if (strcmp(name, "kern.osrelease") == 0) {
            return fillSysctlString(kSpoofedReleaseCStr, oldp, oldlenp);
        }
    }
    return orig_sysctlbyname(name, oldp, oldlenp, newp, newlen);
}

static int (*orig_sysctl)(int *name, u_int namelen, void *oldp, size_t *oldlenp, void *newp, size_t newlen);
static int hook_sysctl(int *name, u_int namelen, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    if (name != NULL && namelen >= 2 && newp == NULL && name[0] == CTL_KERN) {
        if (name[1] == KERN_OSVERSION) {
            return fillSysctlString(kSpoofedBuildCStr, oldp, oldlenp);
        }
        if (name[1] == KERN_OSRELEASE) {
            return fillSysctlString(kSpoofedReleaseCStr, oldp, oldlenp);
        }
    }
    return orig_sysctl(name, namelen, oldp, oldlenp, newp, newlen);
}

static int (*orig_uname)(struct utsname *buf);
static int hook_uname(struct utsname *buf) {
    int ret = orig_uname(buf);
    if (ret == 0 && buf != NULL) {
        strlcpy(buf->release, kSpoofedReleaseCStr, sizeof(buf->release));
    }
    return ret;
}

static CFDictionaryRef (*orig_CFCopySystemVersionDictionary)(void);
static CFDictionaryRef hook_CFCopySystemVersionDictionary(void) {
    CFDictionaryRef origDict = orig_CFCopySystemVersionDictionary();
    if (!origDict) {
        return NULL;
    }
    CFMutableDictionaryRef mutableDict = CFDictionaryCreateMutableCopy(kCFAllocatorDefault, 0, origDict);
    CFRelease(origDict);
    if (mutableDict) {
        CFDictionarySetValue(mutableDict, CFSTR("ProductVersion"), (__bridge CFStringRef)kSpoofedVersionString);
        CFDictionarySetValue(mutableDict, CFSTR("ProductBuildVersion"), (__bridge CFStringRef)kSpoofedBuildVersion);
    }
    return mutableDict;
}

static NSString *(*orig_METAOSGetVersionString)(void);
static NSString *hook_METAOSGetVersionString(void) {
    return kSpoofedVersionString;
}

static NSString *(*orig_METAOSBuildGetVersionString)(void);
static NSString *hook_METAOSBuildGetVersionString(void) {
    return kSpoofedBuildVersion;
}

static NSOperatingSystemVersion (*orig_METAOSGetVersion)(void);
static NSOperatingSystemVersion hook_METAOSGetVersion(void) {
    NSOperatingSystemVersion ver = { kSpoofedMajor, kSpoofedMinor, kSpoofedPatch };
    return ver;
}

static BOOL (*orig_METAOSBuildIsAtLeastiOSMajorVersion)(NSInteger majorVersion);
static BOOL hook_METAOSBuildIsAtLeastiOSMajorVersion(NSInteger majorVersion) {
    return kSpoofedMajor >= majorVersion;
}

static BOOL (*orig_METAAvailabilityIsIOSVersionEquivalentAvailable)(NSInteger major, NSInteger minor, NSInteger patch);
static BOOL hook_METAAvailabilityIsIOSVersionEquivalentAvailable(NSInteger major, NSInteger minor, NSInteger patch) {
    if (kSpoofedMajor != major) {
        return kSpoofedMajor > major;
    }
    if (kSpoofedMinor != minor) {
        return kSpoofedMinor > minor;
    }
    return kSpoofedPatch >= patch;
}

%hook UIViewController

- (void)presentViewController:(UIViewController *)viewControllerToPresent animated:(BOOL)flag completion:(void (^)(void))completion {
    if (viewControllerToPresent != nil) {
        NSString *clsName = NSStringFromClass([viewControllerToPresent class]);
        if ([clsName containsString:@"HCHOSUpdateWallViewController"]) {
            if (completion) {
                completion();
            }
            return;
        }
    }
    %orig;
}

%end

%hook UIDevice

- (NSString *)systemVersion {
    return kSpoofedVersionString;
}

%end

%hook NSProcessInfo

- (NSOperatingSystemVersion)operatingSystemVersion {
    NSOperatingSystemVersion ver = { kSpoofedMajor, kSpoofedMinor, kSpoofedPatch };
    return ver;
}

- (NSString *)operatingSystemVersionString {
    return [NSString stringWithFormat:@"Version %@ (Build %@)", kSpoofedVersionString, kSpoofedBuildVersion];
}

- (BOOL)isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion)version {
    if (kSpoofedMajor != version.majorVersion) {
        return kSpoofedMajor > version.majorVersion;
    }
    if (kSpoofedMinor != version.minorVersion) {
        return kSpoofedMinor > version.minorVersion;
    }
    return kSpoofedPatch >= version.patchVersion;
}

%end

%hook NSDictionary

+ (id)dictionaryWithContentsOfFile:(NSString *)path {
    id result = %orig;
    if (isSystemVersionPlistPath(path)) {
        return spoofedSystemVersionDict(result);
    }
    return result;
}

- (id)initWithContentsOfFile:(NSString *)path {
    id result = %orig;
    if (isSystemVersionPlistPath(path)) {
        return spoofedSystemVersionDict(result);
    }
    return result;
}

+ (id)dictionaryWithContentsOfURL:(NSURL *)url error:(NSError **)error {
    id result = %orig;
    if (url.isFileURL && isSystemVersionPlistPath(url.path)) {
        return spoofedSystemVersionDict(result);
    }
    return result;
}

%end

static void hookSymbolIfPresent(const char *symbolName, void *replacement, void **original) {
    void *sym = dlsym(RTLD_DEFAULT, symbolName);
    if (sym != NULL) {
        MSHookFunction(sym, replacement, original);
    }
}

%ctor {
    NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier];
    if (![bundleID isEqualToString:@"com.facebook.hatch"]) {
        return;
    }
    %init;

    MSHookFunction((void *)sysctlbyname, (void *)hook_sysctlbyname, (void **)&orig_sysctlbyname);
    MSHookFunction((void *)sysctl, (void *)hook_sysctl, (void **)&orig_sysctl);
    MSHookFunction((void *)uname, (void *)hook_uname, (void **)&orig_uname);
    hookSymbolIfPresent("_CFCopySystemVersionDictionary", (void *)hook_CFCopySystemVersionDictionary, (void **)&orig_CFCopySystemVersionDictionary);

    hookSymbolIfPresent("METAOSGetVersionString", (void *)hook_METAOSGetVersionString, (void **)&orig_METAOSGetVersionString);
    hookSymbolIfPresent("METAOSBuildGetVersionString", (void *)hook_METAOSBuildGetVersionString, (void **)&orig_METAOSBuildGetVersionString);
    hookSymbolIfPresent("METAOSGetVersion", (void *)hook_METAOSGetVersion, (void **)&orig_METAOSGetVersion);
    hookSymbolIfPresent("METAOSBuildIsAtLeastiOSMajorVersion", (void *)hook_METAOSBuildIsAtLeastiOSMajorVersion, (void **)&orig_METAOSBuildIsAtLeastiOSMajorVersion);
    hookSymbolIfPresent("METAAvailabilityIsIOSVersionEquivalentAvailable", (void *)hook_METAAvailabilityIsIOSVersionEquivalentAvailable, (void **)&orig_METAAvailabilityIsIOSVersionEquivalentAvailable);
}
