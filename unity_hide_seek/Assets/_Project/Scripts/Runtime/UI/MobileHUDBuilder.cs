using UnityEngine;
using UnityEngine.UI;
using HomiesParty.HideSeek.UI;
using HomiesParty.HideSeek.Character;

namespace HomiesParty.HideSeek.UI
{
    /// <summary>
    /// Constructs the responsive on-screen mobile HUD containing the floating virtual joystick,
    /// touch orbit swipe zone, jump button, and diagnostic FPS overlay.
    /// </summary>
    public static class MobileHUDBuilder
    {
        public static GameObject CreateMobileHUD(BlobCharacterMotor characterMotor)
        {
            GameObject canvasGo = new GameObject("MobileHUD_Canvas");
            Canvas canvas = canvasGo.AddComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            canvasGo.AddComponent<CanvasScaler>();
            canvasGo.AddComponent<GraphicRaycaster>();

            CanvasScaler scaler = canvasGo.GetComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = new Vector2(1920, 1080);
            scaler.matchWidthOrHeight = 0.5f;

            // Ensure EventSystem is present
            if (Object.FindFirstObjectByType<UnityEngine.EventSystems.EventSystem>() == null)
            {
                GameObject esGo = new GameObject("EventSystem");
                esGo.AddComponent<UnityEngine.EventSystems.EventSystem>();
                esGo.AddComponent<UnityEngine.EventSystems.StandaloneInputModule>();
            }

            // 1. Right-side touch orbit area
            GameObject orbitGo = new GameObject("TouchOrbitZone");
            orbitGo.transform.SetParent(canvasGo.transform, false);
            RectTransform orbitRt = orbitGo.AddComponent<RectTransform>();
            orbitRt.anchorMin = new Vector2(0.4f, 0f);
            orbitRt.anchorMax = new Vector2(1f, 1f);
            orbitRt.offsetMin = Vector2.zero;
            orbitRt.offsetMax = Vector2.zero;
            Image orbitImg = orbitGo.AddComponent<Image>();
            orbitImg.color = new Color(0f, 0f, 0f, 0f); // Invisible raycast target
            TouchOrbitZone orbitZone = orbitGo.AddComponent<TouchOrbitZone>();

            // 2. Left-side Virtual Joystick
            GameObject joyRoot = new GameObject("VirtualJoystick");
            joyRoot.transform.SetParent(canvasGo.transform, false);
            RectTransform joyRootRt = joyRoot.AddComponent<RectTransform>();
            joyRootRt.anchorMin = new Vector2(0f, 0f);
            joyRootRt.anchorMax = new Vector2(0f, 0f);
            joyRootRt.anchoredPosition = new Vector2(240f, 240f);
            joyRootRt.sizeDelta = new Vector2(220f, 220f);

            // Joystick Background
            GameObject bgGo = new GameObject("JoystickBackground");
            bgGo.transform.SetParent(joyRoot.transform, false);
            RectTransform bgRt = bgGo.AddComponent<RectTransform>();
            bgRt.sizeDelta = new Vector2(200f, 200f);
            Image bgImg = bgGo.AddComponent<Image>();
            bgImg.color = new Color(0.12f, 0.14f, 0.20f, 0.45f);

            // Joystick Handle
            GameObject handleGo = new GameObject("JoystickHandle");
            handleGo.transform.SetParent(bgGo.transform, false);
            RectTransform handleRt = handleGo.AddComponent<RectTransform>();
            handleRt.sizeDelta = new Vector2(90f, 90f);
            Image handleImg = handleGo.AddComponent<Image>();
            handleImg.color = new Color(0.25f, 0.70f, 0.95f, 0.85f);

            VirtualJoystick joystick = joyRoot.AddComponent<VirtualJoystick>();

            // Use reflection or serialized property helper to wire private serialized fields
            var bgField = typeof(VirtualJoystick).GetField("_backgroundRect", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance);
            if (bgField != null) bgField.SetValue(joystick, bgRt);

            var handleField = typeof(VirtualJoystick).GetField("_handleRect", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance);
            if (handleField != null) handleField.SetValue(joystick, handleRt);

            // 3. Jump Button (Bottom Right)
            GameObject jumpGo = new GameObject("JumpButton");
            jumpGo.transform.SetParent(canvasGo.transform, false);
            RectTransform jumpRt = jumpGo.AddComponent<RectTransform>();
            jumpRt.anchorMin = new Vector2(1f, 0f);
            jumpRt.anchorMax = new Vector2(1f, 0f);
            jumpRt.anchoredPosition = new Vector2(-220f, 220f);
            jumpRt.sizeDelta = new Vector2(130f, 130f);

            Image jumpImg = jumpGo.AddComponent<Image>();
            jumpImg.color = new Color(0.95f, 0.40f, 0.20f, 0.85f);
            Button jumpBtn = jumpGo.AddComponent<Button>();
            if (characterMotor != null)
            {
                jumpBtn.onClick.AddListener(characterMotor.Jump);
            }

            // 4. Diagnostic Performance Counter
            GameObject fpsGo = new GameObject("PerformanceCounter");
            fpsGo.transform.SetParent(canvasGo.transform, false);
            RectTransform fpsRt = fpsGo.AddComponent<RectTransform>();
            fpsRt.anchorMin = new Vector2(0f, 1f);
            fpsRt.anchorMax = new Vector2(0f, 1f);
            fpsRt.anchoredPosition = new Vector2(20f, -20f);
            fpsRt.pivot = new Vector2(0f, 1f);
            fpsRt.sizeDelta = new Vector2(400f, 100f);

            Text fpsText = fpsGo.AddComponent<Text>();
            fpsText.font = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
            fpsText.fontSize = 24;
            fpsText.color = Color.green;
            fpsGo.AddComponent<DiagnosticFpsCounter>();

            return canvasGo;
        }
    }

    /// <summary>
    /// Runtime FPS and frame time diagnostic monitor for mobile performance validation.
    /// </summary>
    public class DiagnosticFpsCounter : MonoBehaviour
    {
        private Text _text;
        private float _deltaTime = 0f;

        private void Awake()
        {
            _text = GetComponent<Text>();
        }

        private void Update()
        {
            _deltaTime += (Time.unscaledDeltaTime - _deltaTime) * 0.1f;
            if (_text != null)
            {
                float msec = _deltaTime * 1000.0f;
                float fps = 1.0f / _deltaTime;
                _text.text = string.Format("{0:0.0} ms ({1:0.} FPS)\nHomies Party: Hide & Seek (Stage 1)", msec, fps);
                if (fps < 30) _text.color = Color.red;
                else if (fps < 55) _text.color = Color.yellow;
                else _text.color = Color.green;
            }
        }
    }
}
