# Part of dcmtag2table, by Felipe Campos Kitamura
# (https://github.com/kitamura-felipe/dcmtag2table), licensed under the Apache
# License, Version 2.0. The text of the license is in the LICENSE file of this folder.
#
# Modified by Thales Matheus Mendonça Santos in 2026: reduced to the function the plugin
# calls.

"""
dcmtag2table (vendored)
-----------------------

Minimal helpers for extracting DICOM tags from explicit file lists.
"""

from .dcmtag2table import dcmtag2table_from_file_list

__all__ = ["dcmtag2table_from_file_list"]
