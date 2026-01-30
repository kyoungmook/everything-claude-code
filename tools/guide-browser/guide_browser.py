#!/usr/bin/env python3
"""
Claude Code Guide Browser - TUI tool for browsing Claude Code configurations.

Browse agents, skills, commands, rules, hooks, contexts, and more.
"""

import os
import re
from pathlib import Path
from typing import Optional

from deep_translator import GoogleTranslator
from rich.markdown import Markdown
from rich.syntax import Syntax
from textual import on
from textual.app import App, ComposeResult
from textual.binding import Binding
from textual.containers import Container, Horizontal, Vertical, VerticalScroll
from textual.widgets import (
    DirectoryTree,
    Footer,
    Header,
    Input,
    Label,
    ListItem,
    ListView,
    Static,
    Tree,
)
from textual.widgets.tree import TreeNode


# Categories with their descriptions
CATEGORIES = {
    "agents": "Subagents for delegated tasks",
    "skills": "Workflow definitions and domain knowledge",
    "commands": "Slash commands for quick execution",
    "rules": "Always-follow guidelines",
    "hooks": "Trigger-based automations",
    "contexts": "Dynamic system prompt injection",
    "mcp-configs": "MCP server configurations",
    "guides": "Development guides",
    "examples": "Reference implementations",
}


def get_project_root() -> Path:
    """Get the project root directory."""
    current = Path(__file__).resolve()
    # Navigate up from tools/guide-browser/guide_browser.py
    return current.parent.parent.parent


def extract_frontmatter(content: str) -> dict:
    """Extract YAML frontmatter from markdown content."""
    frontmatter = {}
    if content.startswith("---"):
        parts = content.split("---", 2)
        if len(parts) >= 3:
            yaml_content = parts[1].strip()
            for line in yaml_content.split("\n"):
                if ":" in line:
                    key, value = line.split(":", 1)
                    frontmatter[key.strip()] = value.strip()
    return frontmatter


def get_file_description(file_path: Path) -> str:
    """Get description from file frontmatter or first line."""
    try:
        content = file_path.read_text(encoding="utf-8")
        frontmatter = extract_frontmatter(content)
        if "description" in frontmatter:
            return frontmatter["description"]
        if "name" in frontmatter:
            return frontmatter["name"]
        # Get first non-empty line after frontmatter
        lines = content.split("\n")
        for line in lines:
            line = line.strip()
            if line and not line.startswith("---") and not line.startswith("#"):
                return line[:60] + "..." if len(line) > 60 else line
    except Exception:
        pass
    return ""


class CategoryTree(Tree):
    """Tree widget for browsing categories."""

    def __init__(self, root_path: Path, id: Optional[str] = None):
        super().__init__("📚 Claude Code Guides", id=id)
        self.root_path = root_path
        self.show_root = True
        self.guide_cursor = True

    def on_mount(self) -> None:
        """Build the category tree on mount."""
        self.root.expand()
        for category, description in CATEGORIES.items():
            category_path = self.root_path / category
            if category_path.exists():
                icon = self._get_category_icon(category)
                node = self.root.add(f"{icon} {category}", data=category_path)
                node.allow_expand = True

    def _get_category_icon(self, category: str) -> str:
        """Get emoji icon for category."""
        icons = {
            "agents": "🤖",
            "skills": "⚡",
            "commands": "📋",
            "rules": "📏",
            "hooks": "🪝",
            "contexts": "🎯",
            "mcp-configs": "🔌",
            "guides": "📖",
            "examples": "💡",
        }
        return icons.get(category, "📁")


class FileList(ListView):
    """List widget for displaying files in a category."""

    def __init__(self, id: Optional[str] = None):
        super().__init__(id=id)
        self.current_path: Optional[Path] = None

    def load_directory(self, path: Path) -> None:
        """Load files from the given directory."""
        self.current_path = path
        self.clear()

        if not path.exists():
            return

        files = []
        for item in sorted(path.iterdir()):
            if item.name.startswith("."):
                continue
            if item.is_file() and item.suffix in (".md", ".json", ".sh"):
                files.append(item)
            elif item.is_dir():
                # Check for SKILL.md or other main files
                skill_file = item / "SKILL.md"
                if skill_file.exists():
                    files.append(skill_file)
                else:
                    # Add directory itself
                    files.append(item)

        for file_path in files:
            if file_path.is_dir():
                item = ListItem(Label(f"📁 {file_path.name}/"))
            else:
                icon = self._get_file_icon(file_path)
                desc = get_file_description(file_path)
                name = file_path.name
                if file_path.name == "SKILL.md":
                    name = f"{file_path.parent.name}/"
                display = f"{icon} {name}"
                if desc:
                    display += f"\n   [dim]{desc[:50]}...[/dim]" if len(desc) > 50 else f"\n   [dim]{desc}[/dim]"
                item = ListItem(Label(display, markup=True))
            item.data = file_path  # type: ignore
            self.append(item)

    def _get_file_icon(self, path: Path) -> str:
        """Get emoji icon for file type."""
        if path.suffix == ".md":
            return "📄"
        elif path.suffix == ".json":
            return "📋"
        elif path.suffix == ".sh":
            return "🔧"
        return "📄"


class ContentViewer(Static):
    """Widget for displaying file content with markdown rendering."""

    can_focus = True

    def __init__(self, id: Optional[str] = None):
        super().__init__("", id=id)
        self.current_file: Optional[Path] = None
        self.original_content: str = ""
        self.translated_content: str = ""
        self.showing_translation: bool = False
        self.translator = GoogleTranslator(source="auto", target="ko")

    def load_file(self, path: Path) -> None:
        """Load and display file content."""
        self.current_file = path
        self.translated_content = ""
        self.showing_translation = False

        if path.is_dir():
            content = f"# 📁 {path.name}\n\n"
            for item in sorted(path.iterdir()):
                if not item.name.startswith("."):
                    icon = "📄" if item.is_file() else "📁"
                    content += f"- {icon} {item.name}\n"
            self.original_content = content
            self.update(Markdown(content))
            return

        try:
            content = path.read_text(encoding="utf-8")
            self.original_content = content
            self._display_content(content)
        except Exception as e:
            self.original_content = ""
            self.update(f"Error loading file: {e}")

    def _display_content(self, content: str) -> None:
        """Render content based on file type."""
        if not self.current_file:
            self.update(content)
            return

        if self.current_file.suffix == ".md":
            self.update(Markdown(content))
        elif self.current_file.suffix == ".json":
            self.update(Syntax(content, "json", theme="monokai", line_numbers=True))
        elif self.current_file.suffix == ".sh":
            self.update(Syntax(content, "bash", theme="monokai", line_numbers=True))
        else:
            self.update(content)

    def translate_content(self) -> str:
        """Translate current content to Korean."""
        if not self.original_content:
            return "No content to translate"

        if self.translated_content:
            return self.translated_content

        try:
            chunks = self._split_for_translation(self.original_content)
            translated_chunks = []
            for chunk in chunks:
                if chunk.strip():
                    translated = self.translator.translate(chunk)
                    translated_chunks.append(translated)
                else:
                    translated_chunks.append(chunk)
            self.translated_content = "".join(translated_chunks)
            return self.translated_content
        except Exception as e:
            return f"Translation error: {e}"

    def _split_for_translation(self, text: str, max_chars: int = 4500) -> list[str]:
        """Split text into chunks for translation API limits."""
        if len(text) <= max_chars:
            return [text]

        chunks = []
        lines = text.split("\n")
        current_chunk = ""

        for line in lines:
            if len(current_chunk) + len(line) + 1 > max_chars:
                if current_chunk:
                    chunks.append(current_chunk)
                current_chunk = line + "\n"
            else:
                current_chunk += line + "\n"

        if current_chunk:
            chunks.append(current_chunk)

        return chunks

    def toggle_translation(self) -> bool:
        """Toggle between original and translated content."""
        if not self.original_content:
            return False

        self.showing_translation = not self.showing_translation

        if self.showing_translation:
            content = self.translate_content()
            self._display_content(f"[🌐 한국어 번역]\n\n{content}")
        else:
            self._display_content(self.original_content)

        return self.showing_translation

    def clear_content(self) -> None:
        """Clear the content viewer."""
        self.current_file = None
        self.original_content = ""
        self.translated_content = ""
        self.showing_translation = False
        self.update("Select a file to view its content")


class SearchResults(ListView):
    """List widget for displaying search results."""

    def __init__(self, id: Optional[str] = None, classes: Optional[str] = None):
        super().__init__(id=id, classes=classes)
        self.results: list[Path] = []

    def show_results(self, results: list[tuple[Path, str, str]]) -> None:
        """Display search results. Each result is (path, match_line, context)."""
        self.clear()
        self.results = []

        if not results:
            item = ListItem(Label("[dim]No results found[/dim]", markup=True))
            self.append(item)
            return

        for path, match_line, context in results[:50]:  # Limit to 50 results
            self.results.append(path)
            rel_path = path.relative_to(get_project_root())
            display = f"📄 [bold]{rel_path}[/bold]\n   {context[:60]}..."
            item = ListItem(Label(display, markup=True))
            item.data = path  # type: ignore
            self.append(item)


class GuideBrowser(App):
    """Main TUI application for browsing Claude Code guides."""

    CSS = """
    Screen {
        layout: grid;
        grid-size: 3;
        grid-columns: 1fr 2fr 3fr;
        grid-rows: auto 1fr auto;
    }

    Header {
        column-span: 3;
    }

    Footer {
        column-span: 3;
    }

    #search-container {
        column-span: 3;
        height: auto;
        padding: 0 1;
        background: $surface;
    }

    #search-input {
        width: 100%;
    }

    #category-tree {
        height: 100%;
        border: solid $primary;
        padding: 0 1;
    }

    #file-list {
        height: 100%;
        border: solid $secondary;
        padding: 0 1;
    }

    #content-scroll {
        height: 100%;
        border: solid $accent;
        padding: 1;
    }

    #content-viewer {
        width: 100%;
    }

    #search-results {
        height: 100%;
        border: solid $warning;
        padding: 0 1;
    }

    .hidden {
        display: none;
    }

    ListItem {
        padding: 0 1;
    }

    ListItem:hover {
        background: $surface-lighten-1;
    }

    ListView > ListItem.--highlight {
        background: $primary 30%;
    }

    Tree {
        padding: 1;
    }

    TreeNode:hover {
        background: $surface-lighten-1;
    }

    ContentViewer {
        background: $surface;
    }
    """

    BINDINGS = [
        Binding("q", "quit", "Quit"),
        Binding("/", "focus_search", "Search"),
        Binding("escape", "clear_search", "Clear Search"),
        Binding("1", "focus_categories", "Categories"),
        Binding("2", "focus_files", "Files"),
        Binding("3", "focus_content", "Content"),
        Binding("t", "translate", "번역"),
        Binding("r", "refresh", "Refresh"),
    ]

    def __init__(self):
        super().__init__()
        self.root_path = get_project_root()
        self.search_mode = False

    def compose(self) -> ComposeResult:
        """Create child widgets."""
        yield Header()
        yield Container(
            Input(placeholder="🔍 Search guides... (press / to focus)", id="search-input"),
            id="search-container",
        )
        yield CategoryTree(self.root_path, id="category-tree")
        yield FileList(id="file-list")
        yield SearchResults(id="search-results", classes="hidden")
        yield VerticalScroll(ContentViewer(id="content-viewer"), id="content-scroll")
        yield Footer()

    def on_mount(self) -> None:
        """Initialize the app."""
        self.title = "Claude Code Guide Browser"
        self.sub_title = str(self.root_path)

        # Set initial content
        viewer = self.query_one("#content-viewer", ContentViewer)
        viewer.update(Markdown(self._get_welcome_message()))

    def _get_welcome_message(self) -> str:
        """Get welcome message content."""
        return """# 👋 Welcome to Claude Code Guide Browser

## Navigation

- **1** - Focus on categories
- **2** - Focus on file list
- **3** - Focus on content viewer
- **/** - Search all guides
- **t** - 🌐 한국어 번역 토글
- **Escape** - Clear search
- **q** - Quit

## Categories

| Category | Description |
|----------|-------------|
| 🤖 agents | Subagents for delegated tasks |
| ⚡ skills | Workflow definitions and domain knowledge |
| 📋 commands | Slash commands for quick execution |
| 📏 rules | Always-follow guidelines |
| 🪝 hooks | Trigger-based automations |
| 🎯 contexts | Dynamic system prompt injection |
| 🔌 mcp-configs | MCP server configurations |
| 📖 guides | Development guides |
| 💡 examples | Reference implementations |

Select a category from the left panel to browse files.
"""

    @on(Tree.NodeSelected)
    def on_tree_node_selected(self, event: Tree.NodeSelected) -> None:
        """Handle category selection."""
        if event.node.data:
            path = event.node.data
            if isinstance(path, Path) and path.is_dir():
                file_list = self.query_one("#file-list", FileList)
                file_list.load_directory(path)

                # Hide search results, show file list
                self.query_one("#search-results").add_class("hidden")
                self.query_one("#file-list").remove_class("hidden")

    @on(ListView.Selected, "#file-list")
    def on_file_selected(self, event: ListView.Selected) -> None:
        """Handle file selection from file list."""
        if hasattr(event.item, "data") and event.item.data:
            path = event.item.data
            viewer = self.query_one("#content-viewer", ContentViewer)
            viewer.load_file(path)

    @on(ListView.Selected, "#search-results")
    def on_search_result_selected(self, event: ListView.Selected) -> None:
        """Handle search result selection."""
        if hasattr(event.item, "data") and event.item.data:
            path = event.item.data
            viewer = self.query_one("#content-viewer", ContentViewer)
            viewer.load_file(path)

    @on(Input.Submitted, "#search-input")
    def on_search_submitted(self, event: Input.Submitted) -> None:
        """Handle search submission."""
        query = event.value.strip()
        if not query:
            self.action_clear_search()
            return

        self.search_mode = True
        results = self._search_guides(query)

        # Show search results, hide file list
        self.query_one("#file-list").add_class("hidden")
        search_results = self.query_one("#search-results", SearchResults)
        search_results.remove_class("hidden")
        search_results.show_results(results)
        search_results.focus()

    def _search_guides(self, query: str) -> list[tuple[Path, str, str]]:
        """Search all guides for the query string."""
        results = []
        query_lower = query.lower()
        pattern = re.compile(re.escape(query), re.IGNORECASE)

        for category in CATEGORIES:
            category_path = self.root_path / category
            if not category_path.exists():
                continue

            for file_path in category_path.rglob("*"):
                if file_path.is_file() and file_path.suffix in (".md", ".json", ".sh"):
                    if file_path.name.startswith("."):
                        continue
                    try:
                        content = file_path.read_text(encoding="utf-8")
                        # Search in filename
                        if query_lower in file_path.name.lower():
                            results.append((file_path, "", f"Filename match: {file_path.name}"))
                            continue
                        # Search in content
                        for i, line in enumerate(content.split("\n"), 1):
                            if pattern.search(line):
                                context = line.strip()
                                results.append((file_path, f"Line {i}", context))
                                break
                    except Exception:
                        pass

        return results

    def action_focus_search(self) -> None:
        """Focus the search input."""
        self.query_one("#search-input", Input).focus()

    def action_clear_search(self) -> None:
        """Clear search and return to normal view."""
        self.search_mode = False
        self.query_one("#search-input", Input).value = ""
        self.query_one("#search-results").add_class("hidden")
        self.query_one("#file-list").remove_class("hidden")

    def action_focus_categories(self) -> None:
        """Focus the category tree."""
        self.query_one("#category-tree", CategoryTree).focus()

    def action_focus_files(self) -> None:
        """Focus the file list."""
        if self.search_mode:
            self.query_one("#search-results", SearchResults).focus()
        else:
            self.query_one("#file-list", FileList).focus()

    def action_focus_content(self) -> None:
        """Focus the content viewer."""
        self.query_one("#content-viewer", ContentViewer).focus()

    def action_refresh(self) -> None:
        """Refresh the current view."""
        file_list = self.query_one("#file-list", FileList)
        if file_list.current_path:
            file_list.load_directory(file_list.current_path)

    def action_translate(self) -> None:
        """Toggle translation of current content."""
        viewer = self.query_one("#content-viewer", ContentViewer)
        if viewer.current_file:
            is_translated = viewer.toggle_translation()
            status = "🌐 한국어" if is_translated else "📄 원본"
            self.notify(f"{status} 보기", timeout=2)
        else:
            self.notify("번역할 파일을 선택하세요", severity="warning", timeout=2)


def main():
    """Run the Guide Browser application."""
    app = GuideBrowser()
    app.run()


if __name__ == "__main__":
    main()
