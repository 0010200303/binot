#!/usr/bin/env python
import os

# godot-cpp as git submodule
env = SConscript("godot-cpp/SConstruct")
env.Append(CPPPATH=["src", "include"])

BUILD_DIR = "build"

sources = Glob("src/*.cpp") + Glob("src/sinks/*.cpp")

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
