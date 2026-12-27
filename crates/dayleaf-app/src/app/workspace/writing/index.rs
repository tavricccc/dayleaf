//! Workspace-wide index of tasks, daily quick thoughts, written dates, and tags.

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};

use dayleaf_markdown::daily::{DateKey, DayPart, TextFormat, Thought, day_place};
use dayleaf_markdown::todos::{TODO_INBOX, Todo, collect_tags, due_on};

/// How many of the notes changed last are kept; the side column shows as many as it has room for.
const RECENT: usize = 20;

/// Aggregated writing-mode data scanned from the active workspace root.
#[derive(Debug, Default, Clone)]
pub(crate) struct WritingIndex {
    /// All parsed tasks across the workspace (`待辦.md` first, then alphabetical by note).
    pub todos: Vec<Todo>,
    /// Quick thoughts grouped by calendar day.
    pub thoughts: BTreeMap<DateKey, Vec<Thought>>,
    /// All dates that have either a non-empty diary or at least one quick thought.
    pub written_days: BTreeSet<DateKey>,
    /// Distinct tags sorted by frequency descending, then alphabetically.
    pub tags: Vec<String>,
    /// Number of open tasks due today or overdue (shown beside `待辦` in the sidebar).
    pub due_today_count: usize,
    /// The notes changed last, newest first; days and the inbox have places of their own.
    pub recent: Vec<PathBuf>,
    /// Whether `待辦.md` exists in the workspace root.
    pub has_inbox: bool,
    /// Monotonic revision bumped after every scan.
    pub revision: u64,
}

impl WritingIndex {
    /// Scan all non-hidden Markdown files beneath `root` and rebuild the writing index.
    pub(crate) fn scan(&mut self, root: &Path, today: DateKey) {
        let mut by_note: Vec<(String, Vec<Todo>)> = Vec::new();
        let mut thoughts: BTreeMap<DateKey, Vec<Thought>> = BTreeMap::new();
        let mut written_days: BTreeSet<DateKey> = BTreeSet::new();
        let mut has_inbox = false;
        let mut recent: Vec<(std::time::SystemTime, PathBuf)> = Vec::new();

        let mut stack = vec![root.to_path_buf()];
        while let Some(dir) = stack.pop() {
            let Ok(entries) = std::fs::read_dir(&dir) else {
                continue;
            };
            for entry in entries.filter_map(Result::ok) {
                let path = entry.path();
                let Some(name) = path.file_name().and_then(|n| n.to_str()) else {
                    continue;
                };
                if name.starts_with('.') {
                    continue;
                }
                let Ok(ft) = entry.file_type() else {
                    continue;
                };
                if ft.is_dir() {
                    stack.push(path);
                    continue;
                }
                if !ft.is_file() || !crate::app::workspace::library::is_note(&path) {
                    continue;
                }
                let Ok(rel) = path.strip_prefix(root) else {
                    continue;
                };
                let rel_str = rel.to_string_lossy().replace('\\', "/");
                if rel_str != TODO_INBOX
                    && day_place(&rel_str).is_none()
                    && !dayleaf_config::templates::is_template(&rel_str)
                    && let Ok(changed) = entry.metadata().and_then(|meta| meta.modified())
                {
                    recent.push((changed, path.clone()));
                }
                if !dayleaf_markdown::is_markdown(&path) {
                    continue;
                }
                if rel_str == TODO_INBOX {
                    has_inbox = true;
                }
                let Ok(raw) = std::fs::read_to_string(&path) else {
                    continue;
                };
                let (_, text) = TextFormat::decode(&raw);

                let note_todos = Todo::parse_all(&text, &rel_str);
                // The checkboxes of a template are no tasks yet.
                if !note_todos.is_empty() && !dayleaf_config::templates::is_template(&rel_str) {
                    by_note.push((rel_str.clone(), note_todos));
                }

                if let Some((date, part)) = day_place(&rel_str) {
                    match part {
                        DayPart::Diary => {
                            if !text.trim().is_empty() {
                                written_days.insert(date);
                            }
                        }
                        DayPart::Thoughts => {
                            let parsed = Thought::parse_all(&text, &rel_str);
                            if !parsed.is_empty() {
                                written_days.insert(date);
                                thoughts.insert(date, parsed);
                            }
                        }
                    }
                }
            }
        }

        // Keep `待辦.md` first, then alphabetical by note path (matches iOS `NoteIndex.swift`).
        by_note.sort_by(|(a, _), (b, _)| {
            let a_inbox = a == TODO_INBOX;
            let b_inbox = b == TODO_INBOX;
            b_inbox.cmp(&a_inbox).then_with(|| a.cmp(b))
        });
        let todos: Vec<Todo> = by_note.into_iter().flat_map(|(_, v)| v).collect();
        let tags = collect_tags(&todos);
        let due_today_count = due_on(&todos, today, &std::collections::HashSet::new(), today)
            .into_iter()
            .filter(|t| !t.done)
            .count();

        self.todos = todos;
        self.thoughts = thoughts;
        self.written_days = written_days;
        self.tags = tags;
        self.due_today_count = due_today_count;
        self.has_inbox = has_inbox;
        recent.sort_by(|a, b| b.cmp(a));
        recent.truncate(RECENT);
        self.recent = recent.into_iter().map(|(_, path)| path).collect();
        self.revision = self.revision.wrapping_add(1);
    }

    /// Return quick thoughts for `day` (empty slice if none).
    pub(crate) fn thoughts_on(&self, day: DateKey) -> &[Thought] {
        self.thoughts.get(&day).map_or(&[], Vec::as_slice)
    }
}
