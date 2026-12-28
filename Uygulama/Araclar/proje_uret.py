#!/usr/bin/env python3
"""Turnaround.xcodeproj dosyasını üretir. App klasörü eşzamanlıdır; yeni dosya eklemek yeniden üretim istemez."""
import hashlib, pathlib
KOK = pathlib.Path(__file__).resolve().parent.parent
i = lambda s: hashlib.md5(("t" + s).encode()).hexdigest()[:24].upper()
o = []
def q(s): return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'
def v(x):
    if isinstance(x, dict): return "{ " + " ".join(f"{q(a)} = {v(b)};" for a, b in x.items()) + " }"
    if isinstance(x, list): return "( " + " ".join(v(b) + "," for b in x) + " )"
    return q(x)
def ekle(k, isa, **a):
    o.append(f"\t\t{i(k)} = {{ isa = {isa}; " + " ".join(f"{a_} = {v(b)};" for a_, b in a.items()) + " };")
    return i(k)

app = ekle("kApp", "PBXFileSystemSynchronizedRootGroup", path="App", sourceTree="<group>")
urun = ekle("uApp", "PBXFileReference", explicitFileType="wrapper.application", includeInIndex="0", path="Turnaround.app", sourceTree="BUILT_PRODUCTS_DIR")
sk = ekle("sk", "PBXFileReference", lastKnownFileType="text", path="Turnaround.storekit", sourceTree="<group>")
urunler = ekle("urunler", "PBXGroup", name="Products", children=[urun], sourceTree="<group>")
ana = ekle("ana", "PBXGroup", children=[app, sk, urunler], sourceTree="<group>")
paket = ekle("paket", "XCLocalSwiftPackageReference", relativePath="../Motor")
bag = ekle("bag", "XCSwiftPackageProductDependency", package=paket, productName="TurnaroundUI")
bagdosya = ekle("bagdosya", "PBXBuildFile", productRef=bag)

def liste(k, ortak, debug, release):
    d = ekle(k + "D", "XCBuildConfiguration", name="Debug", buildSettings={**ortak, **debug})
    r = ekle(k + "R", "XCBuildConfiguration", name="Release", buildSettings={**ortak, **release})
    return ekle(k + "L", "XCConfigurationList", buildConfigurations=[d, r], defaultConfigurationIsVisible="0", defaultConfigurationName="Release")
proje = liste("proje", {"SDKROOT": "iphoneos", "IPHONEOS_DEPLOYMENT_TARGET": "17.0", "SWIFT_VERSION": "6.0", "TARGETED_DEVICE_FAMILY": "1",
    "MARKETING_VERSION": "1.0", "CURRENT_PROJECT_VERSION": "1", "ENABLE_USER_SCRIPT_SANDBOXING": "YES", "CLANG_ENABLE_MODULES": "YES"},
    {"ONLY_ACTIVE_ARCH": "YES", "SWIFT_OPTIMIZATION_LEVEL": "-Onone", "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG", "DEBUG_INFORMATION_FORMAT": "dwarf"},
    {"SWIFT_COMPILATION_MODE": "wholemodule", "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym", "VALIDATE_PRODUCT": "YES"})
hedefL = liste("hedef", {"PRODUCT_NAME": "Turnaround", "PRODUCT_BUNDLE_IDENTIFIER": "dev.leventtcaan.turnaround", "GENERATE_INFOPLIST_FILE": "YES",
    "INFOPLIST_FILE": "Info.plist", "INFOPLIST_KEY_CFBundleDisplayName": "Busy and Broke", "INFOPLIST_KEY_UILaunchScreen_Generation": "YES",
    "INFOPLIST_KEY_UIApplicationSceneManifest_Generation": "YES", "INFOPLIST_KEY_UISupportedInterfaceOrientations": "UIInterfaceOrientationPortrait",
    "INFOPLIST_KEY_LSApplicationCategoryType": "public.app-category.simulation-games", "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
    "CODE_SIGN_STYLE": "Automatic", "LD_RUNPATH_SEARCH_PATHS": "$(inherited) @executable_path/Frameworks"}, {}, {})
faz = lambda k, isa, f: ekle(k, isa, buildActionMask="2147483647", files=f, runOnlyForDeploymentPostprocessing="0")
hedef = ekle("hedef", "PBXNativeTarget", name="Turnaround", productName="Turnaround", buildConfigurationList=hedefL, buildRules=[], dependencies=[],
    buildPhases=[faz("S", "PBXSourcesBuildPhase", []), faz("F", "PBXFrameworksBuildPhase", [bagdosya]), faz("Rz", "PBXResourcesBuildPhase", [])],
    fileSystemSynchronizedGroups=[app], packageProductDependencies=[bag], productReference=urun, productType="com.apple.product-type.application")
kok = ekle("kok", "PBXProject", attributes={"BuildIndependentTargetsInParallel": "1", "LastUpgradeCheck": "2660"}, buildConfigurationList=proje,
    developmentRegion="en", hasScannedForEncodings="0", knownRegions=["en", "tr", "Base"], mainGroup=ana, minimizedProjectReferenceProxies="1",
    packageReferences=[paket], preferredProjectObjectVersion="77", productRefGroup=urunler, projectDirPath="", projectRoot="", targets=[hedef])
d = KOK / "Turnaround.xcodeproj"
(d / "xcshareddata/xcschemes").mkdir(parents=True, exist_ok=True)
(d / "project.pbxproj").write_text("// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {};\n\tobjectVersion = 77;\n\tobjects = {\n" + "\n".join(o) + f"\n\t}};\n\trootObject = {kok};\n}}\n")
ref = f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{hedef}" BuildableName="Turnaround.app" BlueprintName="Turnaround" ReferencedContainer="container:Turnaround.xcodeproj"/>'
(d / "xcshareddata/xcschemes/Turnaround.xcscheme").write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2660" version="1.7">
  <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{ref}</BuildActionEntry></BuildActionEntries></BuildAction>
  <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" allowLocationSimulation="YES">
    <BuildableProductRunnable runnableDebuggingMode="0">{ref}</BuildableProductRunnable>
    <StoreKitConfigurationFileReference identifier="../Turnaround.storekit"/>
  </LaunchAction>
  <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
''')
print("tamam")
