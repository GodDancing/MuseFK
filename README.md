# MuseFK

绕过 **Muse from Meta** (`com.facebook.hatch`) 的 iOS 系统版本检测与强制更新弹窗。

## 主要功能

- 仅作用于 `com.facebook.hatch`，不影响其他应用与系统服务。
- 伪装系统版本信息（`UIDevice`、`NSProcessInfo`、`SystemVersion.plist`、`sysctl` / `sysctlbyname`、`uname`、`_CFCopySystemVersionDictionary`）。
- 兼容处理 Meta 内部版本检测符号（如存在时动态 Hook）。
- 拦截并跳过 `HCHOSUpdateWallViewController` 系统更新提示弹窗。

## 兼容范围

- 最低系统：iOS 14.0
- 支持架构：Rootless（`iphoneos-arm64`）、RootHide（`iphoneos-arm64e`）

## 构建

```bash
# Rootless
make clean package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless

# RootHide
make clean package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=roothide
```
