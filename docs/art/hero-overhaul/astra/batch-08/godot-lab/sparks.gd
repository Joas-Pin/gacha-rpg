extends Node2D
var phase: float = 0.0
var view_size: Vector2 = Vector2(1280, 720)
const COUNT: int = 96
func _draw() -> void:
    var t: float = phase * TAU
    for i in range(COUNT):
        var k: float = float(i)
        var seed: float = fposmod(k * 0.61803398875, 1.0)
        var seed_y: float = fposmod(k * 0.41421356237, 1.0)
        var theta: float = t + k * 2.39996323
        var pos: Vector2 = Vector2(0.06 + 0.88 * seed + 0.019 * cos(theta), 0.08 + 0.84 * seed_y + 0.035 * sin(theta)) * view_size
        var radius: float = (1.0 + fposmod(k, 3.0) * 0.55) * view_size.y / 720.0
        var alpha: float = 0.70 * (0.5 - 0.5 * cos(theta * 2.0))
        draw_circle(pos, radius * 3.0, Color(1.0, 0.67, 0.20, alpha * 0.13), true, -1.0, true)
        draw_line(pos + Vector2(-radius, radius * 2.0), pos + Vector2(radius, -radius * 2.0), Color(1.0, 0.92, 0.65, alpha), 1.0, true)
        draw_circle(pos, radius * 0.7, Color(1.0, 0.96, 0.78, alpha), true, -1.0, true)
