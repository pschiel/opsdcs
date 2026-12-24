-- Visible test projectile for the dog's close-range attack.
declare_weapon({
    category = CAT_SHELLS,
    name = "infantry_dog_bite",
    user_name = _("Dog bite"),
    model_name = "tracer_bullet_red",
    v0 = 1000,
    Dv0 = 0.0012,
    Da0 = 0.0004,
    Da1 = 0,
    mass = 0.1,
    explosive = 0,
    life_time = 0.1,
    caliber = 12.7,
    s = 0,
    j = 0,
    l = 0,
    charTime = 0,
    cx = {1.0, 0.62, 0.65, 0.175, 1.8},
    k1 = 2.9e-08,
    tracer_off = 3, -- visible for the first range test
    scale_tracer = 1,
    cartridge = 0,
})
