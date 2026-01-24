class_name NodeUtils
extends RefCounted

## 节点操作工具库
## 提供安全的节点查找、遍历和依赖注入辅助函数

## 向上递归查找指定类型的父节点
## @param node: 起始节点
## @param target_type: 目标类型 (如 Entity, Node2D 等)
## @return: 找到的第一个符合类型的父节点，未找到返回 null
static func get_first_parent_of_type(node: Node, target_type) -> Node:
	var p = node.get_parent()
	while p:
		if is_instance_of(p, target_type):
			return p
		p = p.get_parent()
	return null

## 在父级链中查找具有指定方法的组件
## 常用于查找接口实现者
static func get_component_implementing(node: Node, method_name: String) -> Node:
	var p = node.get_parent()
	while p:
		if p.has_method(method_name):
			return p
		# 如果父节点是 Entity，尝试在 Entity 的子节点中查找
		if p is Entity:
			for child in p.get_children():
				if child.has_method(method_name):
					return child
		p = p.get_parent()
	return null

## 向下查找指定类型的第一个子节点
## @param parent: 父节点
## @param target_type: 目标类型 (class_name)
## @param recursive: 是否递归查找所有后代 (默认 false)
## @return: 找到的第一个节点，未找到返回 null
static func get_child_of_type(parent: Node, target_type, recursive: bool = false) -> Node:
	for child in parent.get_children():
		if is_instance_of(child, target_type):
			return child
		
		if recursive:
			var found = get_child_of_type(child, target_type, true)
			if found:
				return found
	return null

## 向下查找指定类型的所有子节点
## @param parent: 父节点
## @param target_type: 目标类型
## @param recursive: 是否递归查找
## @return: 节点数组
static func get_children_of_type(parent: Node, target_type, recursive: bool = false) -> Array[Node]:
	var results: Array[Node] = []
	for child in parent.get_children():
		if is_instance_of(child, target_type):
			results.append(child)
		
		if recursive:
			results.append_array(get_children_of_type(child, target_type, true))
	return results
