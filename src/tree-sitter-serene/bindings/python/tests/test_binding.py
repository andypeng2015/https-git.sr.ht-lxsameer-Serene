from unittest import TestCase

import tree_sitter
import tree_sitter_serene


class TestLanguage(TestCase):
    def test_can_load_grammar(self):
        try:
            tree_sitter.Language(tree_sitter_serene.language())
        except Exception:
            self.fail("Error loading Serene grammar")
