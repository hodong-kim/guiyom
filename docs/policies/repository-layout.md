# Repository Layout Policy

The logical structure of guiyom is defined by the Ada package hierarchy.

Directories reflect major package hierarchy boundaries.
Not every subpackage is immediately separated into its own directory.

File names should use snake-case whenever possible.

Source files that share an object-output namespace must also remain distinct after
toolchain object naming. Do not rely only on source extension or letter case when
Ada, C, C++, or generated sources could map to the same object basename. Deliberate
role/language suffixes such as `guiyom-c.adb` and `guiyom-c-runtime.c` are acceptable
when they prevent collisions and keep ownership clear.

The repository layout has the following goals:

- maintain clear package responsibilities
- make file locations predictable
