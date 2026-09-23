"""Blender-only isolated R3 geometry/reference bake; never activates game assets.

Run Blender --background --factory-startup --python this.py -- NEW_OUTPUT.
Evaluated geometry is ray-sampled once per pixel for aligned albedo/normal/
position/height; this is a bake of actual Blender geometry, not AI sprite art.
"""
import hashlib
import json
import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'game/art/3d/tools'))
from dr.spec import PALETTE

PPM = 32
RIGHT = Vector((1, 0, -1)).normalized()
UP = Vector((-1, 2, -1)).normalized()
TOWARD = Vector((1, 1, 1)).normalized()


def godot(value):
    return Vector((value.x, value.z, -value.y))


def blender(value):
    return Vector((value.x, -value.z, value.y))


def color(name):
    text = PALETTE[name][0]
    return [int(text[i:i+2], 16) / 255.0 for i in (0, 2, 4)]


def material(name):
    result = bpy.data.materials.get('DR_SPIKE_' + name)
    if result is None:
        result = bpy.data.materials.new('DR_SPIKE_' + name)
        result.diffuse_color = (*color(name), 1)
    return result


def box(name, center, size, palette, offset):
    # Input geometry is explicitly in Godot-space metres, independent of imports.
    vertices = [blender(Vector(center) + Vector((sx*size[0]/2, sy*size[1]/2, sz*size[2]/2)))
                for sx, sy, sz in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),
                                  (-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]]
    faces = [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    return mesh(name, vertices, faces, palette, offset)


def mesh(name, vertices, faces, palette, offset):
    data = bpy.data.meshes.new(name + '_Mesh')
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = offset
    obj.data.materials.append(material(palette))
    return obj


def tree(offset):
    result = [box('DR_SPIKE_Trunk', (0,1.2,0), (.4,2.4,.4), 'Bark_Oak', offset)]
    for level, radius, height in [(1.4,1.45,1.6),(2.3,1.1,1.5),(3.1,.75,1.3)]:
        vertices = [blender(Vector((radius*math.cos(i*math.tau/10), level,
                                   radius*math.sin(i*math.tau/10)))) for i in range(10)]
        vertices.append(blender(Vector((0,level+height,0))))
        faces = [(i,10,(i+1)%10) for i in range(10)] + [tuple(range(10))]
        result.append(mesh('DR_SPIKE_Canopy',vertices,faces,'Leaf_Green',offset))
    return result


def ramp(offset):
    vertices = [blender(Vector(p)) for p in [(-2,0,-3),(2,0,-3),(2,0,3),(-2,0,3),
                                            (-2,3,-3),(2,3,-3)]]
    faces = [(1,2,3,0),(4,5,1,0),(3,4,0),(5,2,1),(3,2,5,4)]
    return [mesh('DR_SPIKE_Ramp',vertices,faces,'Stone_Warm',offset)]


def create(kind, offset):
    if kind == 'tree': return tree(offset)
    if kind == 'ramp': return ramp(offset)
    if kind == 'plateau': return [box('DR_SPIKE_Plateau',(0,1.5,0),(8,3,6),'Stone_Warm',offset)]
    if kind == 'bridge':
        return [box('DR_SPIKE_Deck',(0,3-.12,0),(8,.24,2),'Wood_Warm',offset),
                box('DR_SPIKE_PostA',(-3.7,1.4,0),(.3,2.8,1.7),'Wood_Dark',offset),
                box('DR_SPIKE_PostB',(3.7,1.4,0),(.3,2.8,1.7),'Wood_Dark',offset)]
    if kind == 'bed':
        return [box('DR_SPIKE_Bed',(0,.3,0),(1.5,.6,2.3),'Wood_Dark',offset),
                box('DR_SPIKE_Blanket',(0,.64,.3),(1.4,.1,1.5),'Cloth_Teal',offset),
                box('DR_SPIKE_Pillow',(0,.7,-.72),(1.1,.18,.6),'Cloth_Cream',offset)]
    if kind == 'object': return [box('DR_SPIKE_Object',(0,.7,0),(.9,1.4,.9),'Metal_Brass',offset)]
    if kind == 'roof': return [box('DR_SPIKE_Roof',(0,4,0),(4,.2,3),'Roof_Slate',offset)]
    raise ValueError(kind)


def save_image(path, width, height, pixels, numeric=False):
    image = bpy.data.images.new(path.stem, width=width, height=height, alpha=True, float_buffer=numeric)
    image.colorspace_settings.name = 'Non-Color' if numeric else 'sRGB'
    image.pixels.foreach_set(pixels)
    image.filepath_raw = str(path)
    image.file_format = 'OPEN_EXR' if numeric else 'PNG'
    image.save()
    bpy.data.images.remove(image)


def bake(kind, objects, offset, output):
    triangles = []
    points = []
    for obj in objects:
        obj.data.calc_loop_triangles()
        center = sum((v.co for v in obj.data.vertices),Vector()) / len(obj.data.vertices)
        for polygon in obj.data.polygons:
            if polygon.normal.dot(polygon.center-center)<=0:
                raise ValueError('Convex spike primitive has inward normal: '+obj.name)
        rgb = list(obj.data.materials[0].diffuse_color[:3])
        for triangle in obj.data.loop_triangles:
            vertices = [godot(obj.matrix_world @ obj.data.vertices[i].co - offset) for i in triangle.vertices]
            normal = godot(triangle.normal).normalized()
            triangles.append({'vertices':[list(p) for p in reversed(vertices)], 'normal':list(normal),'color':rgb})
            points.extend(vertices)
    bounds = [math.floor(min(p.dot(RIGHT) for p in points)*PPM)/PPM,
              math.ceil(max(p.dot(RIGHT) for p in points)*PPM)/PPM,
              math.floor(min(p.dot(UP) for p in points)*PPM)/PPM,
              math.ceil(max(p.dot(UP) for p in points)*PPM)/PPM]
    # One transparent pixel margin per side, shared by every map.
    bounds = [bounds[0]-1/PPM,bounds[1]+1/PPM,bounds[2]-1/PPM,bounds[3]+1/PPM]
    width, height = round((bounds[1]-bounds[0])*PPM), round((bounds[3]-bounds[2])*PPM)
    assert 0<width<=1024 and 0<height<=1024
    maps = {name:[0.0]*(width*height*4) for name in ['albedo','normal','position','height']}
    graph = bpy.context.evaluated_depsgraph_get()
    hits = 0
    for y in range(height):
        for x in range(width):
            plane = RIGHT*(bounds[0]+(x+.5)/PPM)+UP*(bounds[2]+(y+.5)/PPM)
            hit, location, normal, _, obj, _ = bpy.context.scene.ray_cast(graph,
                offset+blender(plane+TOWARD*32),blender(-TOWARD),distance=64)
            if not hit: continue
            if obj.original not in objects: raise ValueError('Cross-asset bake contamination')
            point = godot(location-offset)
            n = godot(normal).normalized()
            i = (y*width+x)*4
            maps['albedo'][i:i+4] = [*obj.original.data.materials[0].diffuse_color[:3],1]
            maps['normal'][i:i+4] = [*(component*.5+.5 for component in n),1]
            maps['position'][i:i+4] = [*point,1]
            maps['height'][i:i+4] = [point.y,0,0,1]
            hits += 1
    folder = output / kind
    folder.mkdir()
    for name, pixels in maps.items():
        save_image(folder/(name+('.png' if name=='albedo' else '.exr')),width,height,pixels,name!='albedo')
    (folder/'geometry.json').write_text(json.dumps(triangles,separators=(',',':'))+'\n')
    return {'size':[width,height],'pixels_per_metre':PPM,'bounds':bounds,
            'pivot_px':[-bounds[0]*PPM,bounds[3]*PPM],'opaque_pixels':hits,
            'triangles':len(triangles),'space':'Godot X/Y/Z, local metres',
            'maps':{'albedo':'sRGB RGBA PNG','normal':'linear EXR unit vector encoded 0..1',
                    'position':'linear EXR local xyz metres','height':'linear EXR local y metres'}}


def main():
    if not bpy.app.background: raise RuntimeError('Only isolated background Blender is allowed')
    destination = Path(sys.argv[sys.argv.index('--')+1]).absolute()
    if destination.exists() or destination.is_relative_to(ROOT/'game'):
        raise ValueError('New output outside active game import paths required')
    if any(p.is_symlink() for p in [destination,*destination.parents]): raise ValueError('Symlink target rejected')
    destination.mkdir(parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    result = {'version':1,'purpose':'R3 isolated renderer comparison, not approved production art',
              'blender':bpy.app.version_string,'camera_toward':list(TOWARD),
              'camera_right':list(RIGHT),'camera_up':list(UP),'assets':{}}
    for index, kind in enumerate(['tree','ramp','plateau','bridge','bed','object','roof']):
        offset = Vector((index*100,0,0))
        objects = create(kind,offset)
        bpy.context.view_layer.update()
        result['assets'][kind] = bake(kind,objects,offset,destination)
        print('BAKED',kind,result['assets'][kind]['size'],flush=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(destination/'DR_R3_RenderSpike.blend'))
    result['source_hashes'] = {str(p.relative_to(ROOT)):hashlib.sha256(p.read_bytes()).hexdigest()
                              for p in [Path(__file__).resolve(),ROOT/'game/art/3d/tools/dr/spec.py']}
    result['hashes'] = {str(p.relative_to(destination)):hashlib.sha256(p.read_bytes()).hexdigest()
                        for p in sorted(destination.rglob('*')) if p.is_file()}
    (destination/'manifest.json').write_text(json.dumps(result,indent=2)+'\n')
    print('R3 BAKE COMPLETE:',destination,flush=True)


if __name__=='__main__': main()
