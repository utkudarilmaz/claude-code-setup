SHARED_CONFIG := $(CURDIR)/config/shared
CLAUDE_CONFIG := $(CURDIR)/config/claude
OMP_CONFIG := $(CURDIR)/config/omp

%-claude: TARGET_DIR := $(HOME)/.claude
%-claude: BACKUP_DIR := $(HOME)/.claude-backups
%-omp: TARGET_DIR := $(HOME)/.omp/agent
%-omp: BACKUP_DIR := $(HOME)/.omp-backups

GREEN := \033[0;32m
YELLOW := \033[0;33m
RED := \033[0;31m
BLUE := \033[0;34m
NC := \033[0m
BOLD := \033[1m

DRY_RUN ?= 0
PRUNE ?=

ifeq ($(DRY_RUN),1)
	DRY_RUN_MSG := $(YELLOW)[DRY RUN]$(NC)
else
	DRY_RUN_MSG :=
endif

APPLY_CLAUDE_SETTINGS := bash scripts/claude/apply-settings.sh
APPLY_OMP_CONFIG := bash scripts/omp/apply-config.sh
SYNC_CONVENTIONS := bash scripts/shared/sync-conventions.sh

CLAUDE_CONVENTIONS = "$(TARGET_DIR)/CLAUDE.md" "$(SHARED_CONFIG)/conventions.md"
# omp gives RULES.md to subagents, but not AGENTS.md.
OMP_CONVENTIONS = "$(TARGET_DIR)/RULES.md" "$(SHARED_CONFIG)/conventions.md" "$(OMP_CONFIG)/conventions.append.md"
OMP_THEME := themes/dark-cyberpunk-prompts.json
OMP_THEME_FILES = "$(TARGET_DIR)/$(OMP_THEME)" "$(OMP_CONFIG)/$(OMP_THEME)"

.DEFAULT_GOAL := help

# ============================================================================
# HELP
# ============================================================================

.PHONY: help
help:
	@echo "$(BOLD)Harness Setup$(NC)"
	@echo ""
	@echo "Agents, skills and hooks ship as the core plugin."
	@echo "These commands sync the settings and conventions a plugin cannot ship."
	@echo ""
	@echo "$(BOLD)Usage:$(NC)"
	@echo "  make <command>-<harness> [DRY_RUN=1]"
	@echo ""
	@echo "$(BOLD)Claude Code$(NC) (~/.claude):"
	@echo "  $(GREEN)update-claude$(NC)    Merge settings.json and copy CLAUDE.md"
	@echo "  $(GREEN)status-claude$(NC)    Show whether the home matches the repo"
	@echo "  $(GREEN)diff-claude$(NC)      Show what update-claude would change"
	@echo "  $(GREEN)backup-claude$(NC)    Copy the home to ~/.claude-backups"
	@echo ""
	@echo "$(BOLD)omp$(NC) (~/.omp/agent):"
	@echo "  $(GREEN)update-omp$(NC)       Merge the settings into config.yml, write RULES.md and the theme"
	@echo "  $(GREEN)status-omp$(NC)       Show whether the home matches the repo"
	@echo "  $(GREEN)diff-omp$(NC)         Show what update-omp would change"
	@echo "  $(GREEN)backup-omp$(NC)       Copy config.yml, RULES.md and the theme to ~/.omp-backups"
	@echo ""
	@echo "$(BOLD)Repository$(NC):"
	@echo "  $(BLUE)test$(NC)             Run the test suites in tests/"
	@echo ""
	@echo "$(BOLD)Options$(NC):"
	@echo "  DRY_RUN=1          Preview changes without writing"
	@echo "  TARGET_DIR=<path>  Use another home for the harness in the command"
	@echo "  BACKUP_DIR=<path>  Put backups in another folder"
	@echo "  PRUNE=\"k ..\"       With update-claude, clear stale settings.json leaves under these keys (never env)"
	@echo ""
	@echo "$(BOLD)Examples$(NC):"
	@echo "  make update-claude                                  # Sync ~/.claude"
	@echo "  make update-claude TARGET_DIR=\$$HOME/.claude-personal # Sync a second home"
	@echo "  make update-omp DRY_RUN=1                           # Preview the omp changes"

# ============================================================================
# UTILITY FUNCTIONS
# ============================================================================

# $(1) file in the home, $(2) its name, $(3) command that succeeds when it is synced
define print_status
	@if [ ! -f "$(1)" ]; then \
		printf "  $(RED)●$(NC) $(2) $(RED)(missing)$(NC)\n"; \
	elif $(3); then \
		printf "  $(GREEN)●$(NC) $(2) $(GREEN)(synced)$(NC)\n"; \
	else \
		printf "  $(YELLOW)●$(NC) $(2) $(YELLOW)(differs)$(NC)\n"; \
	fi
endef

define print_legend
	@echo ""
	@echo "$(BOLD)Legend:$(NC) $(GREEN)●$(NC) synced  $(YELLOW)●$(NC) differs  $(RED)●$(NC) missing"
endef

# ============================================================================
# CLAUDE CODE
# ============================================================================

.PHONY: update-claude
update-claude:
	@echo "$(BOLD)Updating Claude Code in $(TARGET_DIR)...$(NC) $(DRY_RUN_MSG)"
	@[ "$(DRY_RUN)" = "1" ] || mkdir -p "$(TARGET_DIR)"
	@DRY_RUN="$(DRY_RUN)" PRUNE="$(PRUNE)" $(APPLY_CLAUDE_SETTINGS) "$(CLAUDE_CONFIG)/settings.json" "$(TARGET_DIR)"
	@DRY_RUN="$(DRY_RUN)" $(SYNC_CONVENTIONS) $(CLAUDE_CONVENTIONS)

.PHONY: status-claude
status-claude:
	@echo "$(BOLD)Sync Status: $(CURDIR) → $(TARGET_DIR)$(NC)"
	@echo ""
	$(call print_status,$(TARGET_DIR)/settings.json,settings.json,$(APPLY_CLAUDE_SETTINGS) --check "$(CLAUDE_CONFIG)/settings.json" "$(TARGET_DIR)")
	$(call print_status,$(TARGET_DIR)/CLAUDE.md,CLAUDE.md,$(SYNC_CONVENTIONS) --check $(CLAUDE_CONVENTIONS))
	$(print_legend)

.PHONY: diff-claude
diff-claude:
	@echo "$(BOLD)Differences: $(TARGET_DIR) vs $(CURDIR)$(NC)"
	@DRY_RUN=1 $(APPLY_CLAUDE_SETTINGS) "$(CLAUDE_CONFIG)/settings.json" "$(TARGET_DIR)"
	@DRY_RUN=1 $(SYNC_CONVENTIONS) $(CLAUDE_CONVENTIONS)

.PHONY: backup-claude
backup-claude:
	@if [ ! -d "$(TARGET_DIR)" ]; then \
		echo "$(YELLOW)No $(TARGET_DIR) directory to back up$(NC)"; \
	else \
		backup_path="$(BACKUP_DIR)/claude_$$(date +%Y%m%d_%H%M%S)"; \
		if [ "$(DRY_RUN)" = "1" ]; then \
			echo "Would create backup at: $$backup_path"; \
		else \
			mkdir -p "$(BACKUP_DIR)" && \
			cp -RH "$(TARGET_DIR)" "$$backup_path" && \
			echo "$(GREEN)Backup created:$(NC) $$backup_path"; \
		fi \
	fi

# ============================================================================
# OMP
# ============================================================================

.PHONY: update-omp
update-omp:
	@echo "$(BOLD)Updating omp in $(TARGET_DIR)...$(NC) $(DRY_RUN_MSG)"
	@DRY_RUN="$(DRY_RUN)" $(SYNC_CONVENTIONS) $(OMP_THEME_FILES)
	@DRY_RUN="$(DRY_RUN)" $(APPLY_OMP_CONFIG) "$(OMP_CONFIG)/config.json" "$(TARGET_DIR)"
	@DRY_RUN="$(DRY_RUN)" $(SYNC_CONVENTIONS) $(OMP_CONVENTIONS)

.PHONY: status-omp
status-omp:
	@echo "$(BOLD)Sync Status: $(CURDIR) → $(TARGET_DIR)$(NC)"
	@echo ""
	$(call print_status,$(TARGET_DIR)/config.yml,config.yml,$(APPLY_OMP_CONFIG) --check "$(OMP_CONFIG)/config.json" "$(TARGET_DIR)")
	$(call print_status,$(TARGET_DIR)/$(OMP_THEME),$(OMP_THEME),$(SYNC_CONVENTIONS) --check $(OMP_THEME_FILES))
	$(call print_status,$(TARGET_DIR)/RULES.md,RULES.md,$(SYNC_CONVENTIONS) --check $(OMP_CONVENTIONS))
	$(print_legend)

.PHONY: diff-omp
diff-omp:
	@echo "$(BOLD)Differences: $(TARGET_DIR) vs $(CURDIR)$(NC)"
	@DRY_RUN=1 $(SYNC_CONVENTIONS) $(OMP_THEME_FILES)
	@DRY_RUN=1 $(APPLY_OMP_CONFIG) "$(OMP_CONFIG)/config.json" "$(TARGET_DIR)"
	@DRY_RUN=1 $(SYNC_CONVENTIONS) $(OMP_CONVENTIONS)

.PHONY: backup-omp
backup-omp:
	@if [ ! -f "$(TARGET_DIR)/config.yml" ] && [ ! -f "$(TARGET_DIR)/RULES.md" ] && [ ! -f "$(TARGET_DIR)/$(OMP_THEME)" ]; then \
		echo "$(YELLOW)Nothing to back up in $(TARGET_DIR)$(NC)"; \
	else \
		backup_path="$(BACKUP_DIR)/omp_$$(date +%Y%m%d_%H%M%S)"; \
		if [ "$(DRY_RUN)" = "1" ]; then \
			echo "Would create backup at: $$backup_path"; \
		else \
			mkdir -p "$$backup_path" && \
			for file in config.yml RULES.md $(OMP_THEME); do \
				[ -f "$(TARGET_DIR)/$$file" ] || continue; \
				mkdir -p "$$(dirname "$$backup_path/$$file")" && \
				cp "$(TARGET_DIR)/$$file" "$$backup_path/$$file" || exit 1; \
			done && \
			echo "$(GREEN)Backup created:$(NC) $$backup_path"; \
		fi \
	fi

# ============================================================================
# REPOSITORY
# ============================================================================

.PHONY: test
test:
	@for t in tests/*/*.test.sh; do \
		echo "$(BOLD)Running $$t...$(NC)"; \
		bash "$$t" || exit 1; \
		echo ""; \
	done
