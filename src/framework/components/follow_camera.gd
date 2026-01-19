extends Camera2D

@export var follow_target:Node2D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. '_delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	if is_instance_valid(follow_target):
		self.position = follow_target.position
