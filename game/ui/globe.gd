class_name Globe
extends RefCounted
## The camera over the Earth: a perspective view of a sphere that leans back as it comes closer.
## The same few lines of geometry run here, for names and clicks, and in globe.gdshaderinc, for drawing.
## Places are longitude and latitude in degrees. Scale is pixels per map unit of 10 km at the centre.

const R := 637.1                ## Earth's radius in map units
const DEG := 11.12              ## map units in one degree
const TILT := 0.62              ## radians, when close

var eye := Vector3(4, 0, 0)     ## in Earth radii, like everything below
var east := Vector3.UP
var up := Vector3.BACK
var ahead := Vector3.LEFT
var centre := Vector2.ZERO      ## where the view's target sits in the window
var focal := 1000.0
var beyond := 15.0              ## squared distance of the eye from the centre, minus one


static func at(place: Vector2) -> Vector3:
	var lon := deg_to_rad(place.x)
	var lat := deg_to_rad(place.y)
	return Vector3(cos(lat) * cos(lon), cos(lat) * sin(lon), sin(lat))


## 0 where the whole Earth shows, 1 close to the ground.
static func closeness(zoom: float) -> float:
	return smoothstep(1.3, 5.0, zoom)


func aim(place: Vector2, zoom: float, view_centre: Vector2, height: float) -> void:
	centre = view_centre
	focal = height * 1.7
	var target := at(place)
	var lon := deg_to_rad(place.x)
	east = Vector3(-sin(lon), cos(lon), 0)
	var north := target.cross(east)
	var lean := TILT * closeness(zoom)
	var d := focal / (zoom * R)
	var away := target * cos(lean) - north * sin(lean)
	eye = target + away * d
	ahead = -away
	up = east.cross(ahead)
	beyond = d * d + 2.0 * d * cos(lean)   # exact where eye.length_squared() - 1 would lose digits


## The place as seen in the window. Only meaningful where facing() is positive.
func project(p: Vector3) -> Vector2:
	var q := p - eye
	var depth := maxf(q.dot(ahead), 1e-6)
	return centre + Vector2(q.dot(east), -q.dot(up)) * (focal / depth)


## How squarely the ground there faces the eye: 1 straight on, 0 at the horizon, negative behind it.
func facing(p: Vector3) -> float:
	return p.dot((eye - p).normalized())


## The place under a point of the window, or Vector2.INF in the sky.
func place_at(point: Vector2) -> Vector2:
	var s := (point - centre) / focal
	var ray := ahead + east * s.x - up * s.y
	var b := eye.dot(ray)
	var a := ray.length_squared()
	var disc := b * b - a * beyond
	if disc < 0.0 or b > 0.0:
		return Vector2.INF
	var p := eye + ray * (beyond / (-b + sqrt(disc)))
	return Vector2(rad_to_deg(atan2(p.y, p.x)), rad_to_deg(asin(clampf(p.z, -1.0, 1.0))))


func send(m: ShaderMaterial) -> void:
	m.set_shader_parameter("eye", eye)
	m.set_shader_parameter("east", east)
	m.set_shader_parameter("up", up)
	m.set_shader_parameter("ahead", ahead)
	m.set_shader_parameter("centre", centre)
	m.set_shader_parameter("focal", focal)
	m.set_shader_parameter("beyond", beyond)
