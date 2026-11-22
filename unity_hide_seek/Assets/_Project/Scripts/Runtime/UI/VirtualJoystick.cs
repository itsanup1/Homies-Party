using UnityEngine;
using UnityEngine.EventSystems;

namespace HomiesParty.HideSeek.UI
{
    /// <summary>
    /// Lightweight, robust on-screen floating/fixed virtual joystick for mobile touch input.
    /// Handles drag gestures and normalizes 2D directional vectors.
    /// </summary>
    public class VirtualJoystick : MonoBehaviour, IPointerDownHandler, IDragHandler, IPointerUpHandler
    {
        [Header("UI Rect References")]
        [SerializeField] private RectTransform _backgroundRect;
        [SerializeField] private RectTransform _handleRect;

        [Header("Tuning")]
        [SerializeField] private float _handleRange = 64f;
        [SerializeField] private float _deadZone = 0.05f;

        private Vector2 _inputVector = Vector2.zero;
        private Canvas _parentCanvas;
        private Camera _uiCamera;

        public Vector2 Direction => _inputVector;
        public float Horizontal => _inputVector.x;
        public float Vertical => _inputVector.y;

        private void Awake()
        {
            if (_backgroundRect == null) _backgroundRect = GetComponent<RectTransform>();
            _parentCanvas = GetComponentInParent<Canvas>();
            if (_parentCanvas != null && _parentCanvas.renderMode != RenderMode.ScreenSpaceOverlay)
            {
                _uiCamera = _parentCanvas.worldCamera;
            }
        }

        public void OnPointerDown(PointerEventData eventData)
        {
            OnDrag(eventData);
        }

        public void OnDrag(PointerEventData eventData)
        {
            if (_backgroundRect == null || _handleRect == null) return;

            Vector2 position;
            if (RectTransformUtility.ScreenPointToLocalPointInRectangle(
                _backgroundRect,
                eventData.position,
                _uiCamera,
                out position))
            {
                float radius = _handleRange;
                Vector2 clamped = Vector2.ClampMagnitude(position, radius);
                _handleRect.anchoredPosition = clamped;

                Vector2 normalized = clamped / radius;
                if (normalized.magnitude < _deadZone)
                {
                    _inputVector = Vector2.zero;
                }
                else
                {
                    _inputVector = normalized;
                }
            }
        }

        public void OnPointerUp(PointerEventData eventData)
        {
            _inputVector = Vector2.zero;
            if (_handleRect != null)
            {
                _handleRect.anchoredPosition = Vector2.zero;
            }
        }
    }
}
