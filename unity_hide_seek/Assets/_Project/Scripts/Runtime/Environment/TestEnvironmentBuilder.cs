using UnityEngine;

namespace HomiesParty.HideSeek.Environment
{
    /// <summary>
    /// Constructs a clean, stylized test courtyard with colored walls, pillars, ramps, and obstacles
    /// for verifying character movement, camera collisions, and future camouflage hiding spots.
    /// </summary>
    public static class TestEnvironmentBuilder
    {
        public static GameObject CreateTestArena(Material floorMat, Material wallMat, Material pillarMat)
        {
            GameObject arenaRoot = new GameObject("TestEnvironment");

            // 1. Main Ground Floor (30m x 30m)
            GameObject floor = GameObject.CreatePrimitive(PrimitiveType.Plane);
            floor.name = "Floor";
            floor.transform.SetParent(arenaRoot.transform, false);
            floor.transform.localScale = new Vector3(3f, 1f, 3f); // 30m x 30m
            if (floorMat != null) floor.GetComponent<MeshRenderer>().sharedMaterial = floorMat;

            // 2. Surrounding Perimeter Walls (to prevent falling off edge)
            CreateWall(arenaRoot.transform, new Vector3(0f, 2f, 15f), new Vector3(30f, 4f, 1f), wallMat);
            CreateWall(arenaRoot.transform, new Vector3(0f, 2f, -15f), new Vector3(30f, 4f, 1f), wallMat);
            CreateWall(arenaRoot.transform, new Vector3(15f, 2f, 0f), new Vector3(1f, 4f, 30f), wallMat);
            CreateWall(arenaRoot.transform, new Vector3(-15f, 2f, 0f), new Vector3(1f, 4f, 30f), wallMat);

            // 3. Central Obstacles & Camouflage Corners
            // Pillars
            CreatePillar(arenaRoot.transform, new Vector3(-6f, 2.5f, 6f), pillarMat);
            CreatePillar(arenaRoot.transform, new Vector3(6f, 2.5f, 6f), pillarMat);
            CreatePillar(arenaRoot.transform, new Vector3(-6f, 2.5f, -6f), pillarMat);
            CreatePillar(arenaRoot.transform, new Vector3(6f, 2.5f, -6f), pillarMat);

            // Center raised pedestal with ramps
            GameObject pedestal = GameObject.CreatePrimitive(PrimitiveType.Cube);
            pedestal.name = "CenterPedestal";
            pedestal.transform.SetParent(arenaRoot.transform, false);
            pedestal.transform.localPosition = new Vector3(0f, 0.5f, 0f);
            pedestal.transform.localScale = new Vector3(5f, 1f, 5f);
            if (pillarMat != null) pedestal.GetComponent<MeshRenderer>().sharedMaterial = pillarMat;

            // Ramps
            CreateRamp(arenaRoot.transform, new Vector3(0f, 0.5f, -3.5f), 15f, floorMat);
            CreateRamp(arenaRoot.transform, new Vector3(0f, 0.5f, 3.5f), -15f, floorMat);

            return arenaRoot;
        }

        private static void CreateWall(Transform parent, Vector3 pos, Vector3 size, Material mat)
        {
            GameObject wall = GameObject.CreatePrimitive(PrimitiveType.Cube);
            wall.name = "PerimeterWall";
            wall.transform.SetParent(parent, false);
            wall.transform.localPosition = pos;
            wall.transform.localScale = size;
            if (mat != null) wall.GetComponent<MeshRenderer>().sharedMaterial = mat;
        }

        private static void CreatePillar(Transform parent, Vector3 pos, Material mat)
        {
            GameObject pillar = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            pillar.name = "Pillar";
            pillar.transform.SetParent(parent, false);
            pillar.transform.localPosition = pos;
            pillar.transform.localScale = new Vector3(1.4f, 2.5f, 1.4f);
            if (mat != null) pillar.GetComponent<MeshRenderer>().sharedMaterial = mat;
        }

        private static void CreateRamp(Transform parent, Vector3 pos, float xRot, Material mat)
        {
            GameObject ramp = GameObject.CreatePrimitive(PrimitiveType.Cube);
            ramp.name = "Ramp";
            ramp.transform.SetParent(parent, false);
            ramp.transform.localPosition = pos;
            ramp.transform.localScale = new Vector3(3f, 0.3f, 2.8f);
            ramp.transform.localRotation = Quaternion.Euler(xRot, 0f, 0f);
            if (mat != null) ramp.GetComponent<MeshRenderer>().sharedMaterial = mat;
        }
    }
}
