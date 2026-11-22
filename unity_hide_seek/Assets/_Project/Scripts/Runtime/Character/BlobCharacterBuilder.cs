using UnityEngine;

namespace HomiesParty.HideSeek.Character
{
    /// <summary>
    /// Procedurally constructs an original humanoid blob character mesh and hierarchy.
    /// Features unique non-overlapping UVs on an inverted-capsule/pear blob body with cute rounded eyes,
    /// ready for runtime camouflage painting.
    /// </summary>
    public static class BlobCharacterBuilder
    {
        public static GameObject CreateBlobCharacter(Material bodyMaterial, Material eyeMaterial)
        {
            GameObject root = new GameObject("BlobCharacter");
            root.tag = "Player";

            // Add CharacterController
            CharacterController cc = root.AddComponent<CharacterController>();
            cc.height = 1.4f;
            cc.radius = 0.42f;
            cc.center = new Vector3(0f, 0.7f, 0f);
            cc.stepOffset = 0.3f;
            cc.slopeLimit = 45f;

            // Visual container for squash/stretch
            GameObject visual = new GameObject("Visual");
            visual.transform.SetParent(root.transform, false);

            // 1. Procedural Body Mesh
            GameObject body = new GameObject("Body");
            body.transform.SetParent(visual.transform, false);
            body.transform.localPosition = new Vector3(0f, 0.65f, 0f);

            MeshFilter bodyMf = body.AddComponent<MeshFilter>();
            MeshRenderer bodyMr = body.AddComponent<MeshRenderer>();
            bodyMf.sharedMesh = GenerateBlobMesh(32, 24, 0.42f, 0.55f);
            bodyMr.sharedMaterial = bodyMaterial;
            bodyMr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.On;
            bodyMr.receiveShadows = true;

            // 2. Cute Cartoon Eyes
            CreateEye(visual.transform, new Vector3(-0.14f, 0.85f, 0.35f), eyeMaterial, true);
            CreateEye(visual.transform, new Vector3(0.14f, 0.85f, 0.35f), eyeMaterial, false);

            // Add Character Motor
            BlobCharacterMotor motor = root.AddComponent<BlobCharacterMotor>();

            return root;
        }

        private static void CreateEye(Transform parent, Vector3 localPos, Material mat, bool isLeft)
        {
            GameObject eye = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            eye.name = isLeft ? "LeftEye" : "RightEye";
            eye.transform.SetParent(parent, false);
            eye.transform.localPosition = localPos;
            eye.transform.localScale = new Vector3(0.11f, 0.15f, 0.08f);
            eye.transform.localRotation = Quaternion.Euler(-10f, isLeft ? -12f : 12f, 0f);

            // Remove sphere collider from eye primitive to keep physics clean
            Object.DestroyImmediate(eye.GetComponent<SphereCollider>());

            MeshRenderer mr = eye.GetComponent<MeshRenderer>();
            if (mat != null) mr.sharedMaterial = mat;
        }

        /// <summary>
        /// Generates a smooth, rounded pear-shaped blob mesh with clean cylindrical/spherical UV layout.
        /// </summary>
        public static Mesh GenerateBlobMesh(int lonSegments, int latSegments, float topRadius, float bottomRadius)
        {
            Mesh mesh = new Mesh();
            mesh.name = "BlobMesh_Procedural";

            int vertCount = (lonSegments + 1) * (latSegments + 1);
            Vector3[] vertices = new Vector3[vertCount];
            Vector3[] normals = new Vector3[vertCount];
            Vector2[] uvs = new Vector2[vertCount];
            int[] triangles = new int[lonSegments * latSegments * 6];

            float height = 1.1f;

            int vertIdx = 0;
            for (int lat = 0; lat <= latSegments; lat++)
            {
                float v = (float)lat / latSegments;
                float phi = v * Mathf.PI; // 0 to PI

                // Pear shape modifier: slightly wider at base, tapered round head
                float radiusFactor = Mathf.Sin(phi);
                float y = Mathf.Cos(phi) * (height * 0.5f);
                float currentRadius = Mathf.Lerp(bottomRadius, topRadius, (y + height * 0.5f) / height) * radiusFactor;

                for (int lon = 0; lon <= lonSegments; lon++)
                {
                    float u = (float)lon / lonSegments;
                    float theta = u * Mathf.PI * 2f; // 0 to 2PI

                    float x = Mathf.Sin(theta) * currentRadius;
                    float z = Mathf.Cos(theta) * currentRadius;

                    Vector3 pos = new Vector3(x, y, z);
                    vertices[vertIdx] = pos;
                    normals[vertIdx] = pos.normalized;
                    uvs[vertIdx] = new Vector2(u, v); // Non-overlapping 0 to 1 UV map

                    vertIdx++;
                }
            }

            int triIdx = 0;
            for (int lat = 0; lat < latSegments; lat++)
            {
                for (int lon = 0; lon < lonSegments; lon++)
                {
                    int current = lat * (lonSegments + 1) + lon;
                    int next = current + lonSegments + 1;

                    triangles[triIdx++] = current;
                    triangles[triIdx++] = next;
                    triangles[triIdx++] = current + 1;

                    triangles[triIdx++] = current + 1;
                    triangles[triIdx++] = next;
                    triangles[triIdx++] = next + 1;
                }
            }

            mesh.vertices = vertices;
            mesh.normals = normals;
            mesh.uv = uvs;
            mesh.triangles = triangles;
            mesh.RecalculateTangents();
            mesh.RecalculateBounds();

            return mesh;
        }
    }
}
