# Root-level signals only. Never source project files or print environment values.
run_environment() {
  local group path
  for group in runtime dependencies services setup configuration hosts verification; do
    case "$group" in
      runtime) set -- .tool-versions .mise.toml mise.toml .nvmrc .node-version .python-version .ruby-version .java-version rust-toolchain* global.json ;;
      dependencies) set -- package.json package-lock.json npm-shrinkwrap.json yarn.lock pnpm-{lock,workspace}.yaml bun.lock* pyproject.toml requirements*.txt uv.lock poetry.lock Pipfile* Gemfile* Cargo.{toml,lock} go.{mod,sum,work} composer.{json,lock} pom.xml gradlew *.sln *.csproj ;;
      services) set -- compose*.y*ml docker-compose*.y*ml Dockerfile* .devcontainer ;;
      setup) set -- README* CONTRIBUTING* Makefile Taskfile.* justfile scripts/{setup,bootstrap}* bin/setup ;;
      configuration) set -- .env.example .env.sample .env.template .env.*.example ;;
      hosts) set -- AGENTS.md AGENTS.override.md CLAUDE.md GEMINI.md .claude .codex .opencode opencode.json opencode.jsonc .cursor .github/copilot-instructions.md .agents/skills ;;
      verification) set -- scripts/{check,verify,test}* .github/workflows .gitlab-ci.yml .circleci .husky .pre-commit-config.yaml ;;
    esac
    for path in "$@"; do
      [[ -e "$path" ]] && printf '%s\0%s\0' "$group" "$path"
    done
    :
  done | jq -Rs 'split("\u0000") as $items |
    reduce range(0; ($items|length)-1; 2) as $i
    ({schema:"snitch-devready.environment",schema_version:1,scope:"root",runtime:[],dependencies:[],services:[],setup:[],configuration:[],hosts:[],verification:[]};
     .[$items[$i]] += [$items[$i+1]])'
}
