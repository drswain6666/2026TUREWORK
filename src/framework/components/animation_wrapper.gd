## 动画包装类 (Animation Wrapper)
##
## 纯数据对象，封装动画名称及其优先级。
## [br]用于在状态机或播放队列中进行优先级排序。
class_name AnimationWrapper
extends RefCounted

## 动画名称
var name: String = ""
var is_high_priority:bool = false

func _init(_name:String,_is_high_priority:bool = false) -> void:
	self.name = _name
	self.is_high_priority = _is_high_priority