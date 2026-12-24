-- Export env, after POST /view/free: camera in front of the strike-test lanes on the Kobuleti runway,
-- looking at lanes 4-7 (lane spots from StrikeTest.lanes(10, 200)).
local target = {x = -317962, y = 21, z = 635633}       -- runway centre (between lanes 5 and 6)
local cam = {x = target.x + 0.940 * 140, y = 45, z = target.z - 0.342 * 140} -- 140 m in front, 27 m up
local fx, fy, fz = target.x - cam.x, target.y - cam.y, target.z - cam.z
local n = math.sqrt(fx * fx + fy * fy + fz * fz); fx, fy, fz = fx / n, fy / n, fz / n
local zx, zz = -fz, fx
n = math.sqrt(zx * zx + zz * zz); zx, zz = zx / n, zz / n
local pose = {p = cam, x = {x = fx, y = fy, z = fz},
  y = {x = -zz * fy, y = zz * fx - zx * fz, z = zx * fy}, z = {x = zx, y = 0, z = zz}}
for i = 1, 5 do LoSetCameraPosition(pose) end
local r = LoGetCameraPosition()
return {x = r.p.x, y = r.p.y, z = r.p.z}
