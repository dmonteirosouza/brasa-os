#!/usr/bin/env python3
"""Exercise mesh persistence with the patched Klipper klippy directory."""
import importlib.util
import sys
import tempfile
from configparser import RawConfigParser
from pathlib import Path
from types import ModuleType, SimpleNamespace
from unittest.mock import Mock

from jinja2 import Environment, StrictUndefined


ROOT = Path(__file__).resolve().parents[1]


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def command_error(message):
    return ValueError(message)


def raise_error(message):
    raise command_error(message)


def test_pair(klippy):
    # bed_mesh imports probe support. It is unused by the storage tests.
    sys.modules['mesh_fixture'] = ModuleType('mesh_fixture')
    sys.modules['mesh_fixture.probe'] = ModuleType('mesh_fixture.probe')
    bed_mesh = load('mesh_fixture.bed_mesh', klippy / 'extras/bed_mesh.py')
    config = load('configfile_fixture', klippy / 'configfile.py')
    setup = load('ad5x_setup_fixture', ROOT / 'klipper/extras/ad5x_setup.py')
    gcode = Mock()
    bed = Mock()
    bed.get_mesh.return_value = None
    env = Environment(variable_start_string='{', variable_end_string='}',
                      undefined=StrictUndefined)
    macros = RawConfigParser()
    macros.read(ROOT / 'klipper/ad5x.cfg')
    start = env.from_string(macros['gcode_macro _CHECK_Z_APPLY']['gcode'])
    calibrate = env.from_string(macros['gcode_macro BED_MESH_CALIBRATE']['gcode'])
    tape = SimpleNamespace(toolhead=SimpleNamespace(position=SimpleNamespace(z=10)))
    preview = calibrate.render(params={'PROFILE': 'default'}, rawparams='PROFILE=default',
                               printer=tape)
    assert '_BED_MESH_CALIBRATE_BASE PROFILE=default SAVE=0' in preview
    assert '_SAVE_CENTER_Z' in preview
    for option in ({'ADAPTIVE': 1}, {'SAVE': 0}):
        preview = calibrate.render(params=option, rawparams='', printer=tape)
        assert 'SAVE=0' in preview and '_SAVE_CENTER_Z' not in preview

    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder) / 'printer.cfg'
        path.write_text('[bed_mesh]\n')
        objects = {'gcode': gcode, 'bed_mesh': bed}
        printer = SimpleNamespace(lookup_object=objects.__getitem__,
                                  get_start_args=lambda: {'config_file': str(path)},
                                  command_error=command_error)
        cf = config.ConfigAutoSave(printer)
        cf.autosave = cf
        objects['configfile'] = cf

        def load_profiles():
            regular, _ = cf.load_main_config()
            return bed_mesh.ProfileManager(config.ConfigWrapper(printer, regular, {}, 'bed_mesh'),
                                           bed)

        profiles = load_profiles()
        params = dict(min_x=0., max_x=10., min_y=0., max_y=10., x_count=3, y_count=3,
                      mesh_x_pps=2, mesh_y_pps=2, algo='lagrange', tension=.2)

        def mesh(z):
            result = bed_mesh.ZMesh(params.copy(), 'default')
            result.build_mesh([[z] * 3 for _ in range(3)])
            return result

        # An existing profile relies on the old variable, loaded before
        # a new calibration has ever been applied.
        profiles.save_profile('default', mesh=mesh(0.), ad5x_center_z=-2.9)
        cf.cmd_SAVE_CONFIG(SimpleNamespace(error=command_error))
        path.write_text('\n'.join(line for line in path.read_text().splitlines()
                                  if 'ad5x_center_z' not in line) + '\n')
        profiles = load_profiles()
        assert 'ad5x_center_z' not in profiles.profiles['default']
        production = path.read_bytes()

        def render(profiles, staged=None):
            status = SimpleNamespace(
                bed_mesh=SimpleNamespace(profiles=profiles),
                ad5x_setup=SimpleNamespace(z_sample_mesh_center=staged),
                save_variables=SimpleNamespace(variables={'ad5x_center_z': -2.9}),
                probe=SimpleNamespace(last_probe_position=SimpleNamespace(z=-2.88)),
                configfile=SimpleNamespace(settings=SimpleNamespace(probe=SimpleNamespace(z_offset=0.))),
            )
            return start.render(printer=status, apply_drift=0, max_rise=.5,
                                action_raise_error=raise_error)

        app = setup.AD5XSetup.__new__(setup.AD5XSetup)
        app.printer = printer
        app.step, app.state = 'mesh', 'done'
        app.pending_mesh = None
        app.save_config = cf.cmd_SAVE_CONFIG
        bed.save_profile = profiles.save_profile
        bed.get_mesh.return_value = mesh(.125)
        gcmd = SimpleNamespace(get_float=lambda _: -2.75, error=command_error)
        app.cmd_STAGE_SETUP_MESH(gcmd)
        assert not app._using_sample_mesh()
        assert path.read_bytes() == production
        assert 'centre drift 0.020 mm' in render(profiles.profiles)
        assert profiles.profiles['default']['points'][0][0] == 0.
        app.step, app.state = 'zoffset', 'running'
        assert app._using_sample_mesh()
        app.cmd_LOAD_SETUP_MESH(gcmd)
        bed.set_mesh.assert_called_once_with(app.pending_mesh[0])
        assert '_LOAD_SETUP_MESH' in render(profiles.profiles, -2.75)

        app.cmd_SAVE_CONFIG(gcmd)
        profiles = load_profiles()
        assert profiles.profiles['default']['ad5x_center_z'] == -2.75
        assert profiles.profiles['default']['points'][0][0] == .125
        assert 'centre drift -0.130 mm' in render(profiles.profiles)

        saved_pair = path.read_bytes()
        previous_mesh = mesh(.125)
        bed.get_mesh.return_value = previous_mesh
        app.mesh_bed, app.mesh_nozzle = 60, 140
        app.step, app.state = 'mesh', 'running'
        app.pending_mesh = None
        app._home = app._to_centre = app._heat_and_wait = Mock()
        app._act = app._set = app._scrub = app._gcode_raw = Mock()

        def stop_during_measurement(command):
            if command.startswith('BED_MESH_CALIBRATE '):
                bed.get_mesh.return_value = mesh(.25)
                app.cmd_STAGE_SETUP_MESH(gcmd)
                raise setup.SetupAborted()

        app._gcode = stop_during_measurement
        try:
            app._step_mesh({})
        except setup.SetupAborted:
            assert app.pending_mesh is None
            assert path.read_bytes() == saved_pair
            bed.set_mesh.assert_called_with(previous_mesh)
        else:
            raise AssertionError('Stopping calibration did not discard the new pair')
        profiles.save_profile('default', mesh=mesh(.25))
        try:
            render(profiles.profiles)
        except ValueError as error:
            assert 'no usable default mesh and centre Z' in str(error)
        else:
            raise AssertionError('A raw replacement used an obsolete centre')
        profiles.remove_profile('default')
        try:
            render(profiles.profiles)
        except ValueError as error:
            assert 'no usable default mesh and centre Z' in str(error)
        else:
            raise AssertionError('Printing continued with the saved centre and no mesh')


if __name__ == '__main__':
    test_pair(Path(sys.argv[1]))
    print('Mesh staged, applied, reloaded and rejected when incomplete.')
