# JANUS 本机管理接口

接口管理工作流、提示词和变量规则，不执行提示词，不依赖后台服务。

将请求写成 UTF-8 JSON 文件，在解压目录运行：

```powershell
& './janus.ps1' -RequestFile 'C:/Temp/request.json' -ResponseFile 'C:/Temp/response.json'
```

程序与脚本必须位于同一目录。成功退出码为 0，业务或校验失败为 1，无法写入结果文件为 2。读取响应 JSON 并检查 `ok`；写入建议携带最近一次查询的 `revision`。冲突时重新查询、合并后再提交。

## 操作

| action | 字段与用途 |
|---|---|
| `schema` | 查询可用操作和当前配置路径 |
| `workflow.list` | 列出全部工作流 |
| `workflow.get` | `workflow`：工作流名称 |
| `workflow.upsert` | `workflow`：已有名称；`data`：需要修改的 `name`、`directory`；新增时 `name` 必填，`directory` 选填 |
| `workflow.delete` | `workflow`：删除工作流和它的模板，不删除项目目录 |
| `template.list` | `workflow` |
| `template.get` | `workflow`、`template_id`：读取原始局部变量定义 |
| `template.resolve` | `workflow`、`template_id`：读取包含共享继承后的有效变量定义 |
| `template.upsert` | `workflow`、`template`：新增或修改提示词 |
| `template.delete` | `workflow`、`template_id` |
| `variable.list` | 列出同名共享变量规则 |
| `variable.get` | `variable`：共享变量名 |
| `variable.upsert` | `variable`、`definition`：替换该共享变量的完整规则 |
| `variable.delete` | `variable`：仍被模板或其他共享变量使用时拒绝删除 |
| `cleanup` | 保存清理后的配置；不会导入外部模板 |

响应：`{"ok":true,"result":...,"revision":"..."}`；失败为 `{"ok":false,"error":"..."}`。

`schema` 的 `optional_variables:true` 与 `workflow_directory_optional:true` 分别表示支持选填变量和选填工作目录。

## 工作目录选填

新增工作流时可以只提供名称：

```json
{"action":"workflow.upsert","data":{"name":"MYFLOW"}}
```

不填写工作目录不影响模板使用。修改已有工作流时，省略 `directory` 保留原值，提交 `"directory":""` 清空目录。目录仅作元数据，不要求项目已经存在，不会自动加入提示词正文。

## 提示词管理

先查询工作流和模板，使用实际返回的 ID 修改，保留已有 ID；新增模板可省略 ID，由接口生成。未提交的模板字段保留原值。

```json
{
  "action": "template.upsert",
  "workflow": "WRITING",
  "if_revision": "最近一次查询返回的revision",
  "template": {
    "id": "实际查询得到的模板ID",
    "name": "内容整理",
    "content": "请用{{输出语言}}整理：\n{{内容}}",
    "variables": {
      "内容": {"type":"text"}
    }
  }
}
```

`variables` 是整张模板局部覆盖表：不提交保留原定义，提交 `{}` 清空局部定义。正文变量改名或删除时同步调整局部定义。共享规则按变量名继承，局部定义优先，显式 `{"type":"text"}` 可强制自由填写。

## 下拉与共享变量

```json
{
  "action":"variable.upsert",
  "variable":"输出语言",
  "if_revision":"最近一次查询返回的revision",
  "definition":{"type":"select","options":["简体中文","English"],"default":"简体中文"}
}
```

任何模板使用 `{{输出语言}}` 即可继承该共享下拉。共享规则更新后重新打开填写页生效。共享规则与模板使用同一个 revision。

`select` 选项为 1–200 个非空、不重复的字符串，默认值必须属于选项；必选下拉未设默认值时需要选择后才能投递。`text` 为自由填写。内置 `date`、`time`、`clipboard` 不定义为共享变量。

### 选填变量

文本和下拉定义都可设置 `"optional":true`，省略时为 `false`。例如：

```json
{
  "action":"variable.upsert",
  "variable":"表达风格",
  "if_revision":"最近一次查询返回的revision",
  "definition":{"type":"select","options":["简洁","正式","轻松"],"optional":true}
}
```

选填下拉在界面中额外显示“留空（不指定）”，其实际值为空字符串。不要把这个显示文字或空字符串加入业务 `options`。选填下拉可省略默认值；若设置默认值，它仍必须属于选项集合。

选填规则可用于模板局部定义，也随同名共享变量继承；局部定义优先。预设中明确保存的空值会覆盖默认值。

留空后，预览会省略仅包含空选填变量的独立行，以及由中英文逗号、分号分隔的独立字段。建议使用 `补充要求：{{补充要求}}` 这样的独立行。与其他已填变量混在同一字段时保留该字段，避免误删其他输入。用户输入自身的换行、标点和大括号会原样保留。

### 分组下拉

需要按上级筛选时，可显式设置一级依赖：

```json
{
  "分类":{"type":"select","options":["文档","代码"]},
  "格式":{
    "type":"select",
    "options":["摘要","提纲","补丁"],
    "depends_on":"分类",
    "options_by_value":{"文档":["摘要","提纲"],"代码":["补丁"]}
  }
}
```

上例为变量定义表内容。上级必须是独立下拉，各分组覆盖上级全部选项且非空；`options` 等于各组的去重合集。不声明依赖的下拉独立选择。模板继承分组变量但未包含其上级时，显示选项合集；上级变化后保留仍合法的值，否则使用当前组支持的默认值或清空。

配置保存在 `%LOCALAPPDATA%\JANUS\Prompts\workflows.json`。读取旧数组配置不写盘，下次保存为包含 `version:2`、`shared_variables`、`workflows` 的对象。接口不管理个人填写预设。
