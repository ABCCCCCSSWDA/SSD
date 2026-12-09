# SSD 技术与测试资料

本仓库汇总 SSD 相关学习资料和 SSD 老化测试脚本，便于在多台电脑之间同步。

## 目录

```text
SSD/
├── aging/                         # SSD 批量老化测试脚本
├── SSD.md                         # SSD 技术学习笔记
├── SSD全方位测试用例汇总.md         # SSD 测试用例汇总
└── *.pdf                          # 参考资料
```

## 下载

仓库中的 PDF 使用 Git LFS 管理。首次下载前请安装
[Git LFS](https://git-lfs.com/)，然后执行：

```bash
git lfs install
git clone <仓库地址>
cd SSD
git lfs pull
```

## 老化测试

测试脚本的使用方法、环境依赖和结果说明见
[aging/README.md](aging/README.md)。

运行前请先创建本地配置：

```bash
cd aging
cp conf.json.example conf.json
```

`aging/conf.json` 包含真实设备编号和 BMC 凭据，已被 `.gitignore`
排除，请勿提交到 Git。
