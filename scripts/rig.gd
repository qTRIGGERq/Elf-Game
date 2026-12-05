extends RefCounted
## Обёртка над Skeleton3D: сброс/применение поз, позиции костей и двухзвенный IK.

var sk: Skeleton3D
var idx := {}
var rest := {}


func setup(s: Skeleton3D) -> void:
	sk = s
	for i in s.get_bone_count():
		var n := s.get_bone_name(i)
		idx[n] = i
		rest[n] = s.get_bone_rest(i)


func clear() -> void:
	for n in idx:
		sk.set_bone_pose_rotation(idx[n], Quaternion.IDENTITY)
		sk.set_bone_pose_position(idx[n], rest[n].origin)


func apply(pose: Dictionary) -> void:
	for k in pose:
		if idx.has(k):
			sk.set_bone_pose_rotation(idx[k], Quaternion.from_euler(pose[k]))


func off(b: String, o: Vector3) -> void:
	if idx.has(b):
		sk.set_bone_pose_position(idx[b], rest[b].origin + o)


func wpos(b: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(idx[b]).origin


## Двухзвенный IK: up -> lo -> hd достаёт точку target (в пространстве скелета), pole задаёт сторону локтя.
func ik2(up: String, lo: String, hd: String, target: Vector3, pole: Vector3, w: float) -> void:
	var iu: int = idx[up]
	var il: int = idx[lo]
	var par := sk.get_bone_parent(iu)
	var pg := sk.get_bone_global_pose(par).basis
	var s0 := sk.get_bone_global_pose(iu).origin
	var ru: Vector3 = rest[lo].origin
	var rl: Vector3 = rest[hd].origin
	var a := ru.length()
	var b := rl.length()
	var d := target - s0
	var l := clampf(d.length(), 0.05, (a + b) * 0.999)
	var u := d.normalized()
	var ca := clampf((a * a + l * l - b * b) / (2.0 * a * l), -1.0, 1.0)
	var sa := sqrt(1.0 - ca * ca)
	var pv := pole - s0
	pv -= u * pv.dot(u)
	pv = pv.normalized() if pv.length() > 0.00001 else Vector3.DOWN
	var e := s0 + u * (a * ca) + pv * (a * sa)
	var du := (e - s0).normalized()
	var dl := (s0 + u * l - e).normalized()
	var qu := Quaternion(ru.normalized(), pg.inverse() * du)
	sk.set_bone_pose_rotation(iu, sk.get_bone_pose_rotation(iu).slerp(qu, w))
	var ug := sk.get_bone_global_pose(iu).basis
	var ql := Quaternion(rl.normalized(), ug.inverse() * dl)
	sk.set_bone_pose_rotation(il, sk.get_bone_pose_rotation(il).slerp(ql, w))
