.DEFAULT_GOAL := validate
export ANSIBLE_CONFIG := $(CURDIR)/ansible/ansible.cfg
PACKER_DIR := infrastructure/packer

.PHONY: sync-versions check-versions deps validate template provision site backup restore verify smoke

sync-versions:
	python3 infrastructure/versions.py sync

check-versions:
	python3 infrastructure/versions.py check

deps: check-versions
	python -m pip install -r requirements.txt
	ansible-galaxy collection install -r ansible/requirements.yml
	cd $(PACKER_DIR) && packer init .

validate: check-versions
	bash scripts/validate.sh

template:
	bash scripts/build-template.sh

provision site backup restore verify:
	ansible-playbook ansible/playbooks/$@.yml $(ARGS)

smoke:
	bash scripts/smoke.sh
