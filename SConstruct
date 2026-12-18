#!/usr/bin/env python
import os

_target = ARGUMENTS.get("target", "template_debug")
if _target in ("template_release", "editor"):
    ARGUMENTS.setdefault("lto", "full")

# godot-cpp as git submodule
env = SConscript("godot-cpp/SConstruct")
env.Append(CPPPATH=["src", "include", "include/sinks", "include/sources", "include/schema", "include/bridges"])

BUILD_DIR = "build"

sources = Glob("src/*.cpp") + Glob("src/sinks/*.cpp") + Glob("src/sources/*.cpp") + Glob("src/schema/*.cpp") + Glob("src/bridges/*.cpp")

objects = [
    env.SharedObject(
        target=os.path.join(
            BUILD_DIR,
            os.path.splitext(os.path.relpath(str(source), "src"))[0] + env["OBJSUFFIX"],
        ),
        source=source,
    )
    for source in sources
]

library = env.SharedLibrary(
    "bin/libbinot{}{}".format(env["suffix"], env["SHLIBSUFFIX"]),
    source=objects,
)

# copy library into godot-project
godot_bin = os.path.join("godot-project", "bin")
installed = env.Install(godot_bin, library)

Default([library, installed])
