## 角色追击状态 (Character Chase State)
##
## 角色追击目标敌人的状态。
## [br]使用寻路组件追踪目标，到达攻击范围后切换到攻击状态。
## [br][br]
## [b]状态转换：[/b]
## [br]• → idle: 无命令或目标无效
## [br]• → move: 命令变为移动
## [br]• → attack: 进入攻击范围
class_name CharacterChaseState
extends State

var command_receiver: CommandReceiverComponent
var pathfinding: PathfindingComponent
var ability_controller: AbilityController
var mover: MoverComponent

func enter() -> void:
    if entity:
        command_receiver = entity.get_component(CommandReceiverComponent)
        pathfinding = entity.get_component(PathfindingComponent)
        ability_controller = entity.get_component(AbilityController) as AbilityController
        mover = entity.get_component(MoverComponent) as MoverComponent
        
        entity.play_anim("run")

func physics_update(_delta: float) -> void:
    if not command_receiver or not command_receiver.has_command():
        fsm.change_state("idle")
        return
        
    var cmd = command_receiver.current_command
    if cmd.type == PlayerCommand.Type.MOVE_TO_POS:
        fsm.change_state("move")
        return
        
    var target = command_receiver.get_target_entity() as Node
    if not target or target.is_dead or target == entity:
        command_receiver.clear_command()
        fsm.change_state("idle")
        return
    
    var attack_range = 100.0
    var basic_atk = null
    
    if ability_controller:
        attack_range = ability_controller.get_basic_attack_range()
        basic_atk = ability_controller.basic_attack
    
    var dist = entity.get_physics_position().distance_to(target.get_physics_position())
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
            if mover:
                mover.stop()
            return
        
    if pathfinding:
        entity.play_anim("run")
        # 设置目标位置用 PhysicsCollision（更准确），但路径点和方向计算用根节点（NavigationAgent2D 基于根节点）
        pathfinding.set_target_position(target.get_physics_position())
        var next_pos = pathfinding.get_next_path_position()
        var direction = (next_pos - entity.global_position).normalized()
        
        if mover:
            mover.move_in_direction(direction)

func exit() -> void:
    if entity:
        entity.velocity = Vector2.ZERO
        if mover:
            mover.stop()
