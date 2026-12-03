//! The programs that comma runs. Each one is run by its name from PATH,
//! unless its environment variable names the program to run. The `comma`
//! package sets the variables to the store paths of the programs, like
//! `flake.nix` does, so that they don't have to be in PATH, and so that a
//! package can swap one for another, e.g. Lix for Nix, without building
//! comma again. Every program is named here and nowhere else, so that each
//! one can be swapped

use std::{env, ffi::OsString, process::Command};

/// A program that comma runs
pub struct Tool {
    /// Its name in PATH
    name: &'static str,
    /// The environment variable that names the program to run instead
    var: &'static str,
}

pub const NIX: Tool = Tool {
    name: "nix",
    var: "COMMA_NIX",
};
pub const NIX_ENV: Tool = Tool {
    name: "nix-env",
    var: "COMMA_NIX_ENV",
};
pub const NIX_LOCATE: Tool = Tool {
    name: "nix-locate",
    var: "COMMA_NIX_LOCATE",
};

/// The default of `--picker`, which is also read from `COMMA_PICKER`
pub const FZY: &str = "fzy";

impl Tool {
    /// The program to run: the one in the variable, if it is set and not
    /// empty, otherwise the name
    pub fn program(&self) -> OsString {
        env::var_os(self.var)
            .filter(|program| !program.is_empty())
            .unwrap_or_else(|| self.name.into())
    }

    /// A command that runs the program
    pub fn command(&self) -> Command {
        Command::new(self.program())
    }
}

#[cfg(test)]
mod tests {
    use std::{fs, path::Path};

    use super::*;

    /// A program named in another file would be run from PATH, ignoring its
    /// variable
    #[test]
    fn programs_are_only_named_here() {
        let src = Path::new(env!("CARGO_MANIFEST_DIR")).join("src");
        let names = [NIX.name, NIX_ENV.name, NIX_LOCATE.name, FZY];

        for entry in fs::read_dir(src).unwrap() {
            let path = entry.unwrap().path();
            if path.file_name() == Some("tools.rs".as_ref()) {
                continue;
            }
            let source = fs::read_to_string(&path).unwrap();

            for name in names {
                assert!(
                    !source.contains(&format!("\"{name}\"")),
                    "{} names the program \"{name}\". Use the one in src/tools.rs instead",
                    path.display()
                );
            }
        }
    }
}
