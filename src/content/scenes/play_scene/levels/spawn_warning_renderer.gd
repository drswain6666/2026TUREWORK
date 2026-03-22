## 刷新预警渲染器 (Spawn Warning Renderer)
##
## 在世界坐标显示红色闪烁预警圆形标记。
class_name SpawnWarningRenderer
extends Node2D

@export var marker_radius: float = 18.0
@export var marker_segments: int = 24
@export var blink_interval: float = 0.18
@export var marker_color: Color = Color(1.0, 0.1, 0.1, 0.4)


func show_warning(points: Array[Vector2], duration_seconds: float) -> void:
	if points.is_empty() or duration_seconds <= 0.0:
		return

	var markers: Array[Node2D] = []
	for point: Vector2 in points:
		var marker: Node2D = _create_marker(point)
		add_child(marker)
		markers.append(marker)

	var elapsed: float = 0.0
	var visible_flag: bool = true
	while elapsed < duration_seconds:
		for marker: Node2D in markers:
			if is_instance_valid(marker):
				marker.visible = visible_flag
		visible_flag = not visible_flag
		var step: float = minf(blink_interval, duration_seconds - elapsed)
		elapsed += step
		await get_tree().create_timer(step).timeout

	for marker: Node2D in markers:
		if is_instance_valid(marker):
			marker.queue_free()


func _create_marker(world_position: Vector2) -> Node2D:
	var marker: Node2D = Node2D.new()
	# 预警点按世界坐标放置，避免父节点坐标系导致偏移。
	marker.global_position = world_position

	var polygon: Polygon2D = Polygon2D.new()
	polygon.polygon = _build_circle_polygon(marker_radius, maxi(8, marker_segments))
	polygon.color = marker_color
	polygon.antialiased = true
	marker.add_child(polygon)

	return marker


func _build_circle_polygon(radius: float, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	points.append(Vector2.ZERO)
	for i: int in range(segments + 1):
		var angle: float = TAU * float(i) / float(segments)
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points
