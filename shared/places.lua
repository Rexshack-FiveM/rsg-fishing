-- The docks. npc: x, y, z, heading (the height is put on the ground). bays: where a rented boat appears.
-- The spots are those of well-known boat houses; check them in game.
Docks = {
    { name = 'dock_marina', model = 'ig_floyd', npc = vector4(-794.66, -1510.83, 1.60, 111.0), bays = { vector4(-793.58, -1501.40, 0.3, 111.5), vector4(-796.64, -1502.60, 0.3, 111.5) } },
    { name = 'dock_paleto', model = 's_m_y_dockwork_01', npc = vector4(-278.21, 6638.13, 7.55, 225.0), bays = { vector4(-289.20, 6637.96, 0.6, 45.5) } },
    { name = 'dock_alamo', model = 'a_m_m_hillbilly_02', npc = vector4(1298.56, 4212.42, 33.25, 170.0), bays = { vector4(1297.82, 4209.61, 30.3, 253.5) } },
}

-- Buys protected fish. Not on the map until somebody keeps one.
Fence = { model = 'g_m_m_chigoon_01', npc = vector4(3840.0, 4463.76, 1.72, 270.0), scenario = 'WORLD_HUMAN_SMOKING' }

-- Lakes and rivers: min x, min y, max x, max y, and the lowest and highest water level. Water at sea level anywhere else is the sea.
FreshWater = {
    { -420.0, 3400.0, 2460.0, 4700.0, 27.0, 33.0 },    -- Alamo Sea
    { 1640.0, -130.0, 2110.0, 820.0, 157.0, 164.0 },   -- Land Act Reservoir
    { -360.0, 590.0, 260.0, 1000.0, 193.0, 200.0 },    -- Vinewood lake
    { -1960.0, 4200.0, -160.0, 4720.0, -2.0, 33.0 },   -- Cassidy Creek
    { -2750.0, 2380.0, -160.0, 3150.0, -2.0, 33.0 },   -- Zancudo River and Lago Zancudo
}

-- The deep-sea fishing grounds: from a boat only, with the big fish.
Grounds = {
    radius = 260.0,
    vector2(-1950.0, -1600.0), vector2(-2841.0, -476.0), vector2(-3650.0, 800.0), vector2(-3650.0, 2150.0), vector2(-3224.0, 3663.0),
    vector2(-2700.0, 4750.0), vector2(-1350.0, 6100.0), vector2(-600.0, 7050.0), vector2(1050.0, 7100.0), vector2(2700.0, 6700.0),
    vector2(3850.0, 5250.0), vector2(4250.0, 3600.0), vector2(3500.0, 1700.0), vector2(3300.0, -650.0), vector2(2800.0, -2300.0),
    vector2(900.0, -3850.0), vector2(-750.0, -3500.0),
}

-- 'fresh', 'sea' or 'deep' for a place on the water, or nil when there is no water of that height. onBoat: standing on a boat.
function WaterAt(x, y, z, onBoat)
    for _, a in ipairs(FreshWater) do
        if x >= a[1] and x <= a[3] and y >= a[2] and y <= a[4] and z >= a[5] and z <= a[6] then return 'fresh' end
    end
    if z < -3.0 or z > 3.0 then return end
    if onBoat then
        for _, g in ipairs(Grounds) do if #(vector2(x, y) - g) <= Grounds.radius then return 'deep' end end
    end
    return 'sea'
end
