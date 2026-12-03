/*!
 * The env file: variables of xx defined for one project, they win over what the shell exports.
 *
 * Looked for in this order, the first file which exists is the one, the other is not looked at:
 *
 *   1. <base>/.git/.env    private to one clone by construction: .git is never cloned nor pushed
 *   2. <base>/.env
 *
 * <base> is the root of the git repository the current directory is in (found by walking up,
 * without starting git), outside of a repository the current directory itself.
 *
 * Only variables of xx are taken from the file, the rest of it is ignored without a word.
 * Nothing is expanded: no shell reads the file. An empty value wins too: it switches off
 * what the shell exports.
 *
 * load() is called once, as the first thing in main(): values of the file are put into the
 * environment of the process, so all the code reading env vars (and every child process)
 * works with them without knowing about the file.
 */
use std::collections::HashMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::OnceLock;

pub struct Loaded {
    // the file which was found (also when nothing was taken from it)
    file: Option<PathBuf>,
    // variables of xx found in it, in the order of the file
    values: Vec<(String, String)>,
    // what the shell had before the file was applied, for the variables above
    shell: HashMap<String, Option<String>>,
    // .env tracked by git: the message, nothing was taken from the file
    refused: Option<String>,
}

static LOADED: OnceLock<Loaded> = OnceLock::new();

/**
 * Content of the file as (name, value) pairs, in the order of the file.
 *
 *   # a comment
 *   XX_TMP=plain value            # a comment after a value without quotes
 *   export XX_CONFIG="/path/with \"quotes\"/xx.ts"
 *   XX_NODE_OPTIONS='single $quoted #value'
 *   XX_CONFIRM=
 *
 * Lines which are not NAME=value are skipped. Nothing is expanded.
 */
pub fn parse(text: &str) -> Vec<(String, String)> {
    let mut found = Vec::new();

    for line in text.lines() {
        let line = line.trim();
        if line.is_empty() || line.starts_with('#') {
            continue;
        }

        // "export " in front is allowed and ignored
        let line = match line.strip_prefix("export") {
            Some(rest) if rest.starts_with([' ', '\t']) => rest.trim_start(),
            _ => line,
        };

        let Some((name, raw)) = line.split_once('=') else {
            continue;
        };

        let valid = !name.is_empty()
            && !name.starts_with(|c: char| c.is_ascii_digit())
            && name.chars().all(|c| c.is_ascii_alphanumeric() || c == '_');
        if !valid {
            continue;
        }

        found.push((name.to_string(), value(raw)));
    }

    found
}

// what is after "=": double quoted, single quoted or plain
fn value(raw: &str) -> String {
    let trimmed = raw.trim_start();

    if let Some(rest) = trimmed.strip_prefix('"') {
        // \" and \\ are a quote and a backslash, any other backslash stays as it is
        let mut out = String::new();
        let mut chars = rest.chars().peekable();
        while let Some(c) = chars.next() {
            match c {
                '"' => return out,
                '\\' if matches!(chars.peek(), Some('"') | Some('\\')) => {
                    out.push(chars.next().unwrap());
                }
                _ => out.push(c),
            }
        }
        // no closing quote: everything up to the end of the line
        return out;
    }

    if let Some(rest) = trimmed.strip_prefix('\'') {
        return match rest.find('\'') {
            Some(end) => rest[..end].to_string(),
            None => rest.to_string(),
        };
    }

    // without quotes the value ends at " #" (a comment). "#" glued to the value belongs to it
    let end = raw
        .char_indices()
        .zip(raw.chars().skip(1))
        .find(|((_, c), next)| c.is_whitespace() && *next == '#')
        .map(|((i, _), _)| i)
        .unwrap_or(raw.len());

    raw[..end].trim().to_string()
}

// directories git itself would not walk up into
fn ceilings() -> Vec<PathBuf> {
    std::env::var("GIT_CEILING_DIRECTORIES")
        .unwrap_or_default()
        .split(':')
        .filter(|c| !c.is_empty())
        .map(|c| crate::locate::normalize(Path::new(c)))
        .collect()
}

/**
 * (root of the repository, its git directory) for given directory, walking up.
 * .git which is a file (worktree, submodule) is followed to the directory it points to.
 */
pub fn repository(cwd: &Path, ceilings: &[PathBuf]) -> Option<(PathBuf, PathBuf)> {
    let mut dir = cwd;
    loop {
        if let Some(git) = crate::locate::git_dir(dir) {
            return Some((dir.to_path_buf(), git));
        }
        dir = dir.parent()?;
        if ceilings.iter().any(|c| c == dir) {
            return None;
        }
    }
}

// is <base>/.env in the index of the repository
fn tracked(base: &Path) -> bool {
    Command::new("git")
        .args(["ls-files", "--error-unmatch", "--", ".env"])
        .current_dir(base)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false)
}

/**
 * names - the variables xx takes from the file.
 * Has to be called before anything reads an env var and before any thread is started.
 */
pub fn load(names: &[&str]) {
    let mut loaded = Loaded {
        file: None,
        values: Vec::new(),
        shell: HashMap::new(),
        refused: None,
    };

    if let Ok(cwd) = std::env::current_dir() {
        // (file, can it come with a clone)
        let candidates: Vec<(PathBuf, bool)> = match repository(&cwd, &ceilings()) {
            Some((base, git)) => vec![(git.join(".env"), false), (base.join(".env"), true)],
            None => vec![(cwd.join(".env"), false)],
        };

        for (file, in_worktree) in candidates {
            if !file.is_file() {
                continue;
            }
            let Ok(text) = fs::read_to_string(&file) else {
                continue;
            };

            // name twice in the file: the last one counts
            let mut values: Vec<(String, String)> = Vec::new();
            for (name, value) in parse(&text) {
                if !names.contains(&name.as_str()) {
                    continue;
                }
                values.retain(|(n, _)| *n != name);
                values.push((name, value));
            }

            let base = file.parent().unwrap_or(Path::new("."));
            if in_worktree && !values.is_empty() && tracked(base) {
                loaded.refused = Some(format!(
                    "{} is tracked by git: it is NOT read (a file which comes with a clone must not configure xx). Use .git/.env",
                    file.display()
                ));
            } else {
                for (name, value) in &values {
                    loaded.shell.insert(name.clone(), std::env::var(name).ok());
                    std::env::set_var(name, value);
                }
                loaded.values = values;
            }

            loaded.file = Some(file);
            break;
        }
    }

    let _ = LOADED.set(loaded);
}

// what the shell had before the file was applied
pub fn shell_value(name: &str) -> Option<String> {
    match LOADED.get().and_then(|l| l.shell.get(name)) {
        Some(before) => before.clone(),
        None => std::env::var(name).ok(),
    }
}

// what the file defines, Some(""): defined as empty
pub fn file_value(name: &str) -> Option<String> {
    LOADED
        .get()?
        .values
        .iter()
        .find(|(n, _)| n == name)
        .map(|(_, v)| v.clone())
}

fn imported(loaded: &Loaded) -> Option<String> {
    let file = loaded.file.as_ref()?;
    if loaded.values.is_empty() {
        return None;
    }
    let names: Vec<&str> = loaded.values.iter().map(|(n, _)| n.as_str()).collect();
    Some(format!(
        "{} found and imported: {}",
        file.display(),
        names.join(", ")
    ))
}

// the line every command starts with: the file was imported or refused. None: nothing to say
pub fn summary() -> Option<String> {
    let loaded = LOADED.get()?;
    loaded.refused.clone().or_else(|| imported(loaded))
}

// always one line: the summary, or why there is none
pub fn describe() -> String {
    let Some(loaded) = LOADED.get() else {
        return String::new();
    };
    if let Some(line) = loaded.refused.clone().or_else(|| imported(loaded)) {
        return line;
    }
    match &loaded.file {
        Some(file) => format!(
            "{} found, nothing in it is a variable of xx",
            file.display()
        ),
        None => "no env file (.git/.env, .env): only what the shell defines".to_string(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn pairs(list: &[(&str, &str)]) -> Vec<(String, String)> {
        list.iter()
            .map(|(n, v)| (n.to_string(), v.to_string()))
            .collect()
    }

    #[test]
    fn parser() {
        let text = r#"
# a comment
XX_TMP=plain value            # a comment after a value without quotes
export XX_CONFIG="/bin/bash \"my scripts/hook.sh\" \\ \n ${HOME}"
XX_NODE_OPTIONS='single $quoted #value' # comment
XX_CONFIRM=
not a line at all
  XX_INDENTED = spaces around
1XX=digit
XX_HASH=a#b
XX_ONLY_COMMENT= # nothing
XX_SPACE=" "
XX_TMP=second
export	XX_TAB=tab
exportXX=glued
"#;
        assert_eq!(
            parse(text),
            pairs(&[
                ("XX_TMP", "plain value"),
                ("XX_CONFIG", "/bin/bash \"my scripts/hook.sh\" \\ \\n ${HOME}"),
                ("XX_NODE_OPTIONS", "single $quoted #value"),
                ("XX_CONFIRM", ""),
                ("XX_HASH", "a#b"),
                ("XX_ONLY_COMMENT", ""),
                ("XX_SPACE", " "),
                ("XX_TMP", "second"),
                ("XX_TAB", "tab"),
                ("exportXX", "glued"),
            ])
        );
    }

    #[test]
    fn repository_is_found_walking_up() {
        let root = std::env::temp_dir().join(format!("xx-envfile-{}", std::process::id()));
        let _ = fs::remove_dir_all(&root);
        let deep = root.join("repo/a/b");
        fs::create_dir_all(&deep).unwrap();
        fs::create_dir_all(root.join("repo/.git")).unwrap();

        assert_eq!(
            repository(&deep, &[]),
            Some((root.join("repo"), root.join("repo/.git")))
        );
        // like git: directories listed as ceilings are not walked into
        assert_eq!(repository(&deep, &[root.join("repo")]), None);

        fs::remove_dir_all(&root).unwrap();
    }
}
