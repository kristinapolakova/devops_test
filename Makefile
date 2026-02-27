GREEN = \033[0;32m
BLUE = \033[0;34m
YELLOW = \033[1;33m
NC = \033[0m

help:
	@echo "$(BLUE)Доступные команды:$(NC)"
	@echo "  $(GREEN)make release$(NC)    - Release сборка"
	@echo "  $(GREEN)make debug$(NC)      - Debug сборка"
	@echo "  $(GREEN)make coverage$(NC)   - Coverage сборка"
	@echo "  $(YELLOW)make clean$(NC)      - Очистка временных файлов"
	@echo "  $(YELLOW)make clean-all$(NC)  - Полная очистка (артефакты тоже)"
	@echo "  $(YELLOW)make clean-artifacts$(NC) - Очистить только временные папки в artifacts"
	@echo "  $(GREEN)make init$(NC)       - Создание структуры папок"

init:
	@echo "$(BLUE)Создание структуры папок...$(NC)"
	# Создаем каждую папку отдельно (так работает в WSL)
	mkdir -p artifacts/release
	mkdir -p artifacts/debug
	mkdir -p artifacts/coverage
	mkdir -p history
	mkdir -p reports
	mkdir -p workspace
	@echo "$(GREEN)Готово!$(NC)"

clean:
	@echo "$(BLUE)Очистка временных файлов...$(NC)"
	rm -rf workspace nginx-*.tar.gz nginx-src-* *.log
	rm -rf deb-*
	rm -rf artifacts/release artifacts/debug artifacts/coverage
	rm -rf artifacts/\{release\,debug\,coverage\}/
	@echo "$(GREEN)Очистка завершена$(NC)"
	@echo "$(YELLOW)Артефакты в artifacts/ и отчеты сохранены$(NC)"

clean-all:
	@echo "$(BLUE)Полная очистка (удаление всех артефактов)...$(NC)"
	rm -rf workspace nginx-*.tar.gz nginx-src-* *.log
	rm -rf deb-*
	rm -rf artifacts/* history/* reports/* logs/*
	rm -rf artifacts/\{release\,debug\,coverage\}/
	@echo "$(GREEN)Полная очистка завершена$(NC)"

release:
	@echo "$(BLUE)Запуск Release сборки...$(NC)"
	./build_pipeline.sh release

debug:
	@echo "$(BLUE)Запуск Debug сборки...$(NC)"
	./build_pipeline.sh debug

coverage:
	@echo "$(BLUE)Запуск Coverage сборки...$(NC)"
	./build_pipeline.sh coverage

permissions:
	@echo "$(BLUE)Установка прав на выполнение...$(NC)"
	chmod +x build_pipeline.sh scripts/*.sh
	@echo "$(GREEN)Готово!$(NC)"

.DEFAULT_GOAL := help