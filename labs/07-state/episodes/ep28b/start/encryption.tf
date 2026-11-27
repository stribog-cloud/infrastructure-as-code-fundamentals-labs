# Encryption of the state at rest. Without this, the state in the store is plain JSON:
# anyone who can read the bucket reads every value in it, secrets included (episode 28
# showed demo_token). With it, OpenTofu encrypts the state before it leaves this
# machine and decrypts it when it reads it: the store only ever holds ciphertext.
#
# key_provider pbkdf2: turns a passphrase into an encryption key. method aes_gcm: the
# cipher that uses the key. state: encrypt the state with that method. The passphrase is
# the input variable passphrase, read from the environment (TF_VAR_state_passphrase) after
# source store/.env: it is never written in a .tf file.
#
# Migration: while the state in the store is still plain JSON, the state block names a
# fallback (the plain method, used to read the old state once), and the method
# "unencrypted" line defines it. Run tofu apply -refresh-only, which writes the state
# encrypted. Then delete the fallback block and that method line, add enforced = true
# (OpenTofu then refuses an unencrypted state, even by mistake), and run tofu plan.
variable "state_passphrase" {
  description = "Passphrase for the state's encryption key (TF_VAR_state_passphrase)"
  type        = string
  sensitive   = true
}

terraform {
  encryption {
    method "unencrypted" "migrate" {}

    # LAB SHORTCUT: the passphrase comes from store/.env, next to the store's keys.
    # A real team keeps it in a secrets manager or a KMS, with a key provider for it.
    key_provider "pbkdf2" "lab" {
      passphrase = var.state_passphrase
    }

    method "aes_gcm" "lab" {
      keys = key_provider.pbkdf2.lab
    }

    state {
      method = method.aes_gcm.lab

      fallback {
        method = method.unencrypted.migrate
      }
    }
  }
}
