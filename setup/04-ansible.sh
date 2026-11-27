#!/usr/bin/env bash
# Unit 4: install Ansible on your computer (the control node; the VMs need nothing,
# they already have Python 3). This is the way the Ansible documentation shows for
# systems like Ubuntu, with pipx:
# https://docs.ansible.com/ansible/latest/installation_guide/intro_installation.html
# The version is locked. Safe to run again.
set -euo pipefail
ANSIBLE_CORE_VERSION=${ANSIBLE_CORE_VERSION:-2.22.0}

sudo apt install -y pipx
# ansible-core: Ansible and its built-in modules, all this lab needs
pipx install "ansible-core==$ANSIBLE_CORE_VERSION"
# puts ~/.local/bin on your PATH: log out and back in, or open a new terminal
pipx ensurepath
export PATH="$HOME/.local/bin:$PATH"
ansible --version
