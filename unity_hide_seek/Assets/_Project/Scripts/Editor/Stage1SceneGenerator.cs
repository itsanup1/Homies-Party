using UnityEngine;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine.SceneManagement;
using UnityEngine.Rendering.Universal;
using UnityEngine.Rendering;
using HomiesParty.HideSeek.Character;
using HomiesParty.HideSeek.CameraSystems;
using HomiesParty.HideSeek.UI;
using HomiesParty.HideSeek.Environment;

namespace HomiesParty.HideSeek.Editor
{
    /// <summary>
    /// Headless and Editor tool for generating Stage 1 scenes, materials, URP assets, and GameObjects.
    /// Can be executed from the CLI via -executeMethod HomiesParty.HideSeek.Editor.Stage1SceneGenerator.GenerateStage1Scene
    /// </summary>
    public static class Stage1SceneGenerator
    {
        private const string ScenePath = "Assets/_Project/Scenes/Stage1_TestArena.unity";
        private const string MaterialDir = "Assets/_Project/Materials/";

        [MenuItem("Homies Party/Generate Stage 1 Scene")]
        public static void GenerateStage1Scene()
        {
            Debug.Log("[Stage1SceneGenerator] Beginning automated scene generation...");

            // 1. Ensure directories exist
            if (!AssetDatabase.IsValidFolder("Assets/_Project")) AssetDatabase.CreateFolder("Assets", "_Project");
            if (!AssetDatabase.IsValidFolder("Assets/_Project/Scenes")) AssetDatabase.CreateFolder("Assets/_Project", "Scenes");
            if (!AssetDatabase.IsValidFolder("Assets/_Project/Materials")) AssetDatabase.CreateFolder("Assets/_Project", "Materials");

            // 2. Create or locate URP pipeline assets
            SetupURPAsset();

            // 3. Create Materials
            Shader urpLitShader = Shader.Find("Universal Render Pipeline/Lit");
            if (urpLitShader == null) urpLitShader = Shader.Find("Standard"); // Fallback

            Material bodyMat = GetOrCreateMaterial("Mat_BlobBody", urpLitShader, new Color(0.95f, 0.95f, 0.96f), 0.2f);
            Material eyeMat = GetOrCreateMaterial("Mat_BlobEye", urpLitShader, new Color(0.1f, 0.1f, 0.12f), 0.8f);
            Material floorMat = GetOrCreateMaterial("Mat_Floor", urpLitShader, new Color(0.85f, 0.82f, 0.76f), 0.1f);
            Material wallMat = GetOrCreateMaterial("Mat_Wall", urpLitShader, new Color(0.35f, 0.45f, 0.55f), 0.3f);
            Material pillarMat = GetOrCreateMaterial("Mat_Pillar", urpLitShader, new Color(0.72f, 0.48f, 0.32f), 0.4f);

            // 4. Create new scene
            Scene scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);

            // 5. Build Environment
            GameObject env = TestEnvironmentBuilder.CreateTestArena(floorMat, wallMat, pillarMat);

            // 6. Build Blob Character
            GameObject character = BlobCharacterBuilder.CreateBlobCharacter(bodyMat, eyeMat);
            character.transform.position = new Vector3(0f, 0.1f, -5f);
            BlobCharacterMotor motor = character.GetComponent<BlobCharacterMotor>();

            // 7. Build Main Camera
            GameObject camGo = new GameObject("Main Camera");
            camGo.tag = "MainCamera";
            Camera cam = camGo.AddComponent<Camera>();
            cam.clearFlags = CameraClearFlags.Skybox;
            cam.fieldOfView = 60f;
            cam.nearClipPlane = 0.3f;
            cam.farClipPlane = 100f;
            camGo.AddComponent<AudioListener>();

            // Add URP Camera Data if available
            var camData = camGo.AddComponent<UniversalAdditionalCameraData>();
            if (camData != null)
            {
                camData.renderPostProcessing = false; // Keep high FPS on mobile
            }

            ThirdPersonOrbitCamera orbitCam = camGo.AddComponent<ThirdPersonOrbitCamera>();
            orbitCam.Target = character.transform;

            // 8. Build Directional Sun Light
            GameObject sunGo = new GameObject("Directional Light (Sun)");
            Light sun = sunGo.AddComponent<Light>();
            sun.type = LightType.Directional;
            sun.color = new Color(1f, 0.96f, 0.88f);
            sun.intensity = 1.25f;
            sun.shadows = LightShadows.Soft;
            sunGo.transform.rotation = Quaternion.Euler(50f, -30f, 0f);

            var lightData = sunGo.AddComponent<UniversalAdditionalLightData>();

            // 9. Build Mobile HUD & Joystick
            GameObject hud = MobileHUDBuilder.CreateMobileHUD(motor);

            // 10. Save Scene
            EditorSceneManager.SaveScene(scene, ScenePath);
            AssetDatabase.SaveAssets();
            AssetDatabase.Refresh();

            // Set Build Settings Scenes
            EditorBuildSettingsScene[] buildScenes = new EditorBuildSettingsScene[]
            {
                new EditorBuildSettingsScene(ScenePath, true)
            };
            EditorBuildSettings.scenes = buildScenes;

            Debug.Log($"[Stage1SceneGenerator] Successfully generated and configured scene at: {ScenePath}");
        }

        private static Material GetOrCreateMaterial(string name, Shader shader, Color color, float smoothness)
        {
            string path = $"{MaterialDir}{name}.mat";
            Material mat = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (mat == null)
            {
                mat = new Material(shader);
                mat.name = name;
                if (mat.HasProperty("_BaseColor")) mat.SetColor("_BaseColor", color);
                else if (mat.HasProperty("_Color")) mat.SetColor("_Color", color);

                if (mat.HasProperty("_Smoothness")) mat.SetFloat("_Smoothness", smoothness);
                AssetDatabase.CreateAsset(mat, path);
            }
            return mat;
        }

        private static void SetupURPAsset()
        {
            // Set Quality & Graphics Settings to URP asset if present
            string urpAssetPath = "Assets/_Project/Settings/URP_Mobile_Asset.asset";
            if (!AssetDatabase.IsValidFolder("Assets/_Project/Settings"))
            {
                AssetDatabase.CreateFolder("Assets/_Project", "Settings");
            }

            UniversalRenderPipelineAsset urpAsset = AssetDatabase.LoadAssetAtPath<UniversalRenderPipelineAsset>(urpAssetPath);
            if (urpAsset == null)
            {
                // Create minimal mobile URP Asset via reflection/scriptable object
                urpAsset = ScriptableObject.CreateInstance<UniversalRenderPipelineAsset>();
                AssetDatabase.CreateAsset(urpAsset, urpAssetPath);
            }

            GraphicsSettings.defaultRenderPipeline = urpAsset;
            QualitySettings.renderPipeline = urpAsset;
        }
    }
}
