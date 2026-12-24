-- Minimal independently seeded random number generator for DCS environments
-- where math.randomseed is unavailable. Each call returns a number in [0, 1).
-- Usage: local random = newSeededRandom(12345); local value = random()

local function newSeededRandom(seed)
    local modulus = 4294967296
    local state = math.floor(seed) % modulus

    return function()
        state = (1664525 * state + 1013904223) % modulus
        return state / modulus
    end
end

return newSeededRandom
