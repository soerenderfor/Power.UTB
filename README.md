---
Module Name: Power.UTB
Module Guid: 134ecc7e-9951-480c-8cb8-68fa8c09bb0c
Help Version: {{ 1.0.0.0 }}
Locale: en-US
---

# Power.UTB (Ultimate ToolBox)

PowerShell Ultimate Toolbox for automation and system administration.


The module is built with focus on:
- Reusability
- Structure and scalability
- Automation
- Best practices

---

## ⚙️ Installation

### Local Development
```powershell
Import-Module .\Power.UTB.psd1 -Force
```

### From Repository
```powershell
git clone <repo-url>
Import-Module .\Power.UTB.psd1
```

---

## 🧾 Logging

- Centralized logging function
- Fallback if file logging fails
- Automatic log directory creation

---

## 🧪 Dry Run

Most functions supports simulation:
```powershell
-WhatIf
```

---

## 📚 Examples

```powershell
# Import module
Import-Module Power.UTB

```

---

## 🤝 Contributing

Pull requests are welcome.

---

## 📄 License

MIT License

---

## 👤 Author

Developed by Soeren Kahr

---

## 💡 Note

This module is designed as a central toolbox (Ultimate ToolBox) for PowerShell automation and enterprise-level scripting.
