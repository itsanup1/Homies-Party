using UnityEngine;
using UnityEngine.EventSystems;

namespace HomiesParty.HideSeek.UI
{
    /// <summary>
    /// Invisible drag zone spanning the right half of the screen for orbit camera rotation gestures.
    /// </summary>
    public class TouchOrbitZone : MonoBehaviour, IPointerDownHandler, IDragHandler, IPointerUpHandler
    {
        [SerializeField] private float _sensitivity = 0.25f;

        private Vector2 _lastTouchPos;
        private Vector2 _delta;
        private bool _isDragging;

        public Vector2 Delta => _delta;
        public bool IsDragging => _isDragging;

        public void OnPointerDown(PointerEventData eventData)
        {
            _isDragging = true;
            _lastTouchPos = eventData.position;
            _delta = Vector2.zero;
        }

        public void OnDrag(PointerEventData eventData)
        {
            if (!_isDragging) return;
            Vector2 current = eventData.position;
            _delta = (current - _lastTouchPos) * _sensitivity;
            _lastTouchPos = current;
        }

        public void OnPointerUp(PointerEventData eventData)
        {
            _isDragging = false;
            _delta = Vector2.zero;
        }

        private void LateUpdate()
        {
            // Reset delta after frame consumption if no new drag event fired
            _delta = Vector2.Lerp(_delta, Vector2.zero, Time.deltaTime * 15f);
        }
    }
}
