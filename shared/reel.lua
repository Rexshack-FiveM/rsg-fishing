-- The fight, as plain numbers: no game functions, so it can be tested outside the game. The client runs it every frame.
-- Reeling brings the fish closer and tightens the line. While the fish runs, the line tightens much faster: let go and wait.
Reel = { speed = 3.4 } -- metres per second with a fish that does not fight

-- power: the fish against the rod. About 0.4 is easy, 1.0 hard, 1.5 nearly hopeless. dist: metres of line.
function Reel.new(power, dist)
    return { power = power, start = dist, dist = dist, tension = 0.35, stamina = 1.0, running = false, timer = 1.5, strain = 0.0, slack = 0.0 }
end

-- One step of dt seconds. reeling: the button is held. Returns nil while it goes on, or 'landed', 'snap' or 'lost'.
function Reel.step(s, dt, reeling, random)
    random = random or math.random
    s.timer = s.timer - dt
    if s.timer <= 0 then
        s.running = not s.running
        s.timer = s.running and 0.9 + random() * (0.8 + s.power * 0.9) or 1.8 + random() * 2.4
    end
    -- A tired fish pulls less.
    s.stamina = math.max(0.35, s.stamina - dt * (0.012 + 0.03 * s.tension) / math.max(0.4, s.power))
    local pull = s.power * (0.45 + 0.55 * s.stamina) * (s.running and 1.0 or 0.22)
    if reeling then
        s.tension = s.tension + (0.16 + pull * 0.85) * dt
        s.dist = s.dist - Reel.speed * math.max(0.15, 1.0 - pull * 0.75) * dt
    else
        s.tension = s.tension - math.max(0.12, 0.55 - pull * 0.3) * dt
        if s.running then s.dist = s.dist + (0.6 + pull * 2.0) * dt end
    end
    s.tension = math.max(0.0, math.min(1.0, s.tension))
    s.strain = s.tension >= 1.0 and s.strain + dt or math.max(0.0, s.strain - dt)
    s.slack = s.tension <= 0.02 and s.slack + dt or 0.0
    if s.strain >= 0.45 then return 'snap' end
    if s.slack >= 2.2 or s.dist > s.start + 45.0 then return 'lost' end
    if s.dist <= 1.5 then return 'landed' end
end

-- The shortest time a fight over this much line can take.
function Reel.least(dist) return math.max(0.0, dist - 1.5) / Reel.speed end
