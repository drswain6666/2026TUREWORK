class_name PlayerChaseState
extends State

var command_receiver: CommandReceiverComponent
var pathfinding: PathfindingComponent
var ability_controller: AbilityController

func enter() -> void:
    if not command_receiver: command_receiver = entity.get_node_or_null("CommandReceiverComponent")
    if not pathfinding: pathfinding = entity.get_node_or_null("PathfindingComponent")
    if not ability_controller: ability_controller = entity.get_node_or_null("AbilityController")
    
    if entity:
        entity.play_anim("run")

func physics_update(_delta: float) -> void:
    if not command_receiver or not command_receiver.has_command():
        fsm.change_state("idle")
        return
        
    var cmd = command_receiver.current_command
    if cmd.type == PlayerCommand.Type.MOVE_TO_POS:
        fsm.change_state("move")
        return
        
    var target = command_receiver.get_target_entity() as Entity
    if not target or target.is_dead or target == entity:
        command_receiver.clear_command()
        fsm.change_state("idle")
        return
    
    var attack_range = 100.0
    var basic_atk = null
    
    if ability_controller:
        attack_range = ability_controller.get_basic_attack_range()
        basic_atk = ability_controller.basic_attack
    
    var dist = entity.global_position.distance_to(target.global_position)
    if dist <= attack_range:
        var can_attack = true
        if basic_atk:
            if ability_controller.cooldowns.get(basic_atk, 0.0) > 0.0:
                can_attack = false
        
        if can_attack:
            fsm.change_state("attack")
            return
        else:
            entity.play_anim("idle")
            if entity.mover_component:
                entity.mover_component.move_in_direction(Vector2.ZERO)
            return
        
    if pathfinding:
        entity.play_anim("run")
        pathfinding.set_target_position(target.global_position)
        var next_pos = pathfinding.get_next_path_position()
        var direction = (next_pos - entity.global_position).normalized()
        
        if entity.mover_component:
            entity.mover_component.move_in_direction(direction)

func exit() -> void:
    if entity:
        entity.velocity = Vector2.ZERO
        if entity.mover_component:
            entity.mover_component.move_in_direction(Vector2.ZERO)
            entity.mover_component.move_in_direction(Vector2.ZERO)
