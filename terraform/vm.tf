resource "azurerm_public_ip" "vm" {
  name                = "pip-${var.project_name}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = var.tags
}

resource "azurerm_network_interface" "vm" {
  name                = "nic-${var.project_name}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = var.tags

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.vm.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.vm.id
  }
}

# User-assigned (not system-assigned) identity: it is a separate resource, so it
# and its Key Vault role SURVIVE when the VM is replaced (custom_data, SSH key...).
resource "azurerm_user_assigned_identity" "vm" {
  name                = "id-vm-${var.project_name}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = var.tags
}

resource "azurerm_linux_virtual_machine" "main" {
  name                  = "vm-${var.project_name}"
  location              = azurerm_resource_group.main.location
  resource_group_name   = azurerm_resource_group.main.name
  size                  = var.vm_size
  admin_username        = var.admin_username
  network_interface_ids = [azurerm_network_interface.vm.id]
  tags                  = var.tags

  disable_password_authentication = true

  # Managed identity ("badge"): lets processes on the VM (External Secrets
  # Operator) get Azure tokens from the local metadata endpoint (IMDS),
  # without any stored password. Used to read secrets from Key Vault.
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.vm.id]
  }

  # cloud-init: runs once on first boot. Changing it forces the VM to be REPLACED.
  custom_data = base64encode(templatefile("${path.module}/cloud-init.yaml.tftpl", {
    admin_username = var.admin_username
    k3s_version    = var.k3s_version
    k9s_version    = var.k9s_version
  }))

  admin_ssh_key {
    username   = var.admin_username
    public_key = trimspace(var.ssh_public_key)
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
    disk_size_gb         = 30
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
}
# Daily auto-shutdown: a cost guardrail in case I forget to deallocate the VM
resource "azurerm_dev_test_global_vm_shutdown_schedule" "main" {
  virtual_machine_id = azurerm_linux_virtual_machine.main.id
  location           = azurerm_resource_group.main.location
  enabled            = true

  daily_recurrence_time = var.auto_shutdown_time # "HHmm", 24h format
  timezone              = var.auto_shutdown_timezone

  notification_settings {
    enabled = false
  }
  tags = var.tags
}