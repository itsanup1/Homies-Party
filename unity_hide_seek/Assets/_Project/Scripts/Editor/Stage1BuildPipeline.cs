using System;
using System.IO;
using UnityEngine;
using UnityEditor;
using UnityEditor.Build.Reporting;

namespace HomiesParty.HideSeek.Editor
{
    /// <summary>
    /// Automated, reproducible headless Android APK build script.
    /// Configures ARM64, IL2CPP, target SDK, stripped debugging, and outputs an optimized standalone APK.
    /// Can be executed via:
    /// Unity.exe -batchmode -quit -projectPath . -executeMethod HomiesParty.HideSeek.Editor.Stage1BuildPipeline.BuildAndroidApk -logFile build.log
    /// </summary>
    public static class Stage1BuildPipeline
    {
        private const string OutputDirectory = "Builds/Android";
        private const string ApkName = "HomiesParty_HideSeek_Stage1.apk";

        [MenuItem("Homies Party/Build Android APK")]
        public static void BuildAndroidApk()
        {
            Debug.Log("[Stage1BuildPipeline] Starting Android APK Build Pipeline...");

            // 1. Ensure scene exists and is built
            Stage1SceneGenerator.GenerateStage1Scene();

            // 2. Configure Player Settings for Android ARM64 IL2CPP
            EditorUserBuildSettings.SwitchActiveBuildTarget(BuildTargetGroup.Android, BuildTarget.Android);
            
            PlayerSettings.companyName = "HomiesParty";
            PlayerSettings.productName = "Hide and Seek 3D";
            PlayerSettings.SetApplicationIdentifier(BuildTargetGroup.Android, "com.homiesparty.hideseek");
            PlayerSettings.bundleVersion = "1.0.0";
            PlayerSettings.Android.bundleVersionCode = 1;

            // Scripting Backend: IL2CPP + ARM64
            PlayerSettings.SetScriptingBackend(BuildTargetGroup.Android, ScriptingImplementation.IL2CPP);
            PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARM64;
            
            // Android API levels
            PlayerSettings.Android.minSdkVersion = AndroidSdkVersions.AndroidApiLevel30; // Android 11
            PlayerSettings.Android.targetSdkVersion = AndroidSdkVersions.AndroidApiLevelAuto; // Match highest installed build-tools

            // Orientation: Landscape left/right
            PlayerSettings.defaultInterfaceOrientation = UIOrientation.LandscapeLeft;
            PlayerSettings.allowedAutorotateToLandscapeLeft = true;
            PlayerSettings.allowedAutorotateToLandscapeRight = true;
            PlayerSettings.allowedAutorotateToPortrait = false;
            PlayerSettings.allowedAutorotateToPortraitUpsideDown = false;

            // Graphics APIs: Vulkan primary, OpenGLES3 fallback
            PlayerSettings.SetGraphicsAPIs(BuildTarget.Android, new UnityEngine.Rendering.GraphicsDeviceType[]
            {
                UnityEngine.Rendering.GraphicsDeviceType.Vulkan,
                UnityEngine.Rendering.GraphicsDeviceType.OpenGLES3
            });

            // Directory preparation
            string projectRoot = Path.GetFullPath(Path.Combine(Application.dataPath, ".."));
            string fullOutputDir = Path.Combine(projectRoot, OutputDirectory);
            if (!Directory.Exists(fullOutputDir))
            {
                Directory.CreateDirectory(fullOutputDir);
            }
            string apkFullPath = Path.Combine(fullOutputDir, ApkName);

            // Build Options
            BuildPlayerOptions buildPlayerOptions = new BuildPlayerOptions();
            buildPlayerOptions.scenes = new string[] { "Assets/_Project/Scenes/Stage1_TestArena.unity" };
            buildPlayerOptions.locationPathName = apkFullPath;
            buildPlayerOptions.target = BuildTarget.Android;
            buildPlayerOptions.options = BuildOptions.None; // Release build

            Debug.Log($"[Stage1BuildPipeline] Output APK path: {apkFullPath}");

            BuildReport report = BuildPipeline.BuildPlayer(buildPlayerOptions);
            BuildSummary summary = report.summary;

            if (summary.result == BuildResult.Succeeded)
            {
                Debug.Log($"[Stage1BuildPipeline] BUILD SUCCEEDED! Total size: {summary.totalSize / (1024f * 1024f):F2} MB. Duration: {summary.totalTime.TotalSeconds:F1}s");
            }
            else if (summary.result == BuildResult.Failed)
            {
                Debug.LogError($"[Stage1BuildPipeline] BUILD FAILED! Errors: {summary.totalErrors}");
                foreach (var step in report.steps)
                {
                    foreach (var msg in step.messages)
                    {
                        if (msg.type == LogType.Error || msg.type == LogType.Exception)
                        {
                            Debug.LogError($"[BuildError] {msg.content}");
                        }
                    }
                }
                EditorApplication.Exit(1);
            }
        }
    }
}
