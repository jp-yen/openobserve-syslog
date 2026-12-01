-- cef.lua - Port 999: CEF (Common Event Format) ログパーサー
-- フォーマット: CEF:version|vendor|product|version|class_id|name|severity|extension
package.path = package.path .. ";/fluent-bit/scripts/?.lua"
local common = require("common")

function process(tag, timestamp, record)
    local out, raw = common.create_base_record(tag, timestamp, record, 999, "s_cef")

    if raw == "" then return 1, timestamp, out end

    -- CEF ヘッダーの解析 (パイプ区切り 8フィールド)
    local ver, vendor, prod, dver, cls, name, sev, ext =
        raw:match("CEF:([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|?(.*)")

    if not ver then
        out["parse_type"] = "CEF_FALLBACK"
        return 1, timestamp, out
    end

    local trimmed_vendor = common.trim(vendor)
    local trimmed_prod   = common.trim(prod)
    local trimmed_name   = common.trim(name)

    -- 共通フィールドの設定
    out["cef_version"]           = common.trim(ver)
    out["device_vendor"]         = trimmed_vendor
    out["device_product"]        = trimmed_prod
    out["device_version"]        = common.trim(dver)
    out["device_event_class_id"] = common.trim(cls)
    out["name"]                  = trimmed_name
    out["priority"]              = common.get_priority(common.trim(sev))
    out["program"]               = trimmed_vendor .. "/" .. trimmed_prod
    out["message"]               = trimmed_name

    -- 拡張フィールド (Extension) のパース
    local gen_ts
    if ext and ext ~= "" then
        local kv = common.parse_kv(ext)
        for k, v in pairs(kv) do
            out["_cef." .. k] = v
        end
        -- msg フィールドがあれば message を上書き
        if kv["msg"] then out["message"] = kv["msg"] end
        -- rt / agentRt: エポックミリ秒 -> Unix epoch float
        local rt = kv["agentRt"] or kv["rt"]
        if rt then gen_ts = common.epoch_to_unix(rt) end
    end

    out["parse_type"] = "CEF"
    return 1, (gen_ts or timestamp), out
end
