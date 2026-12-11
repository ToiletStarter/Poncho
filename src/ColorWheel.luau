local ColorWheel = {}

local path = "Poncho/assets/color-wheel.png"
local characters = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local alphabet = {}
local cache = setmetatable({}, {__mode = "k"})
local encoded = [[iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAMAAAD04JH5AAADAFBMVEUdIf+ln//nl+f/X1//nyD/Yhr/WqLYG/b/nqMd2/7/Hhyn0//b2/P/11f/p19XX/9fm//mW+f/GJ//HF+WHf9Z4v/93hqvaP//0ppaDf8QV/8an///Dg75APv5+wD/bQD/AG0A/24Abv8YFf8Arv8A/64A+vob/xX/pwCq/wCqAP//AKfzAOzz7AD/EhIQEP9gAP9g/wAQ/xAA7e0IFP8A/1sI/xQAW///ZQD/AGX56wD5AOv/FRUA6upcAP+lAP8Anf8A/52l/wBc/wAAX///pAD/mgD/AKT/AJoA/1+sAP+s/wBXAP8B/7Ef/wxX/wD/aAAAmf//AGhY/wEA/5mQ/wEB/18AAADz+/MP/Pb0/G/0/E+v/PTP/PT0/K/0/M9Q/PQv/PRw/PT0/A/0/C/0/I+Q/PQv/69v/89P/88v/09v/0+v/y+P/2/3p/av/69P/y9Q/4+v/8/P/08w/29v/y/P/69v/2/P/2+P/0+v/1D2d/f2V/dv/4/2N/fP/y/3t/aP/68v/88Q/3BP/6+v/4+v/3D31/dv/xBP/0+P/8+P/48v/45v/68v/y/P/8/2F/f2x/f3R/eP/zD3Z/ZP/2/3h/YQ/6/35/b2l/f3J/b3CPfP/xDQ/48Q/9AQ/zAQ/xBP/xCP/xGv/xAv/xEQ/08R/48Pd/8A/wEvh/9wx///d8//RzD/h0//h3D/V27/N8//V89Pt///d47/xy//N07/t48vt///Z6+vJ///V4+Pd/+wSP//x6//ty//568vV/9vd//OV//PZ//Pt/9vV/9vF/8vpv//p29Px///N6//Z1AAAP9Pl///x2//Fy7/JxD/l6//J85vl/9vp///J29v1///1zD/JzAvZ///1xD/F9D/F6//F4//F2//F08wd///l47/x89uR/8Rlv8Qp/9vN/8vyP+PF/+PR/8vR/+PV/+PZ/9vJ///54//52+Pl/8wF/+Pp/9PJ/9PN/+P1/+P5///hxD/p0//N4//Zy//t8//186vF/9PZ/+vN/9FOApPAAABAHRSTlP9/////v3//f/9/P/////////9/f3//P///P39CQsLCQkGBhIODgwSCAkJCJyco5sPD5ujWp1anZ2dWlpSUqKinp6ioleeV55XV1RUVNTWVFlZWcpZ1dkA//3////////////9//////////////////////////////////////////3//////f///////////////////v////z+//3+/f79/v7+/v0D//////////////////////////////////////////////8C/////f////////////7////////////+/v///////////////////////f//////////VuiXBAAADRhJREFUeNq923l0VOUZBvCbTDammYxJdIqSfYUiIktdQBT3utelvZXU0DakCzSIC9gWkVpKxdoiUhZliyjCWPYiNAWBQkUpxLAoBSGIKNLWKmjBhrX0W9732+4ydySnzzmSHP7w+d3nuzMhyYxlJ5nm8vKL4dOLab5CA39BPitM9v9nJVV+cXkzb7711iuvvPJ8mnNprrrqqptv5o7CJBHBAc3N5az8Vmg+X/ZjCKOQL1HY7oBmeunl5d3PN6IBzs0kubCQLhGYYAWuJ+2W5d8PBG4oLGw3AKvvbbFg8+s8/4CcPn1aAUzPzOxbGJBgBavvbmn9rxv9FMCSCZk+ffqFwQhWgPreWO8JOG0COKFvAEICgHr11mefJdWPK5wFgFx+s1KvAj6hwTvvTzQaYML06YLgP4Llf/m91XoAHDnyySfOfho5wIQJgtDXfwTL7/LLuzv6jxwR/T6ACSxyhK6FyQPUy0fAEZ6A/ZLgN4Ll2S8vH/otS+k/ePAgAs7wKIBp0wzChV3trskByu1yy9IAFvYfoeXO/jNnlP5pksAFmYVeAsujv7elAdiftP3o0YMH3QGZOkAjZNJjKAwMaC4z+i3sP3pUALwHeGzaNJ1AACR93W9Fy/X27+7Sbx3l4f0f/BPyKiRX9NPohD38S5RdUhgEQK7ftd8S/R+QmP2v5tIIgCBwAApcNrBc+i+9wGeAD3gcA2Aee0wXTKP9e7w3sBz/5Cu79AKIExCNevRLwMSJEw3Cnj1CcGNXxwYmgF6/zEckEhCNSsC/eL4MWb9+veg3CdtRkJeXeaPj0WiZj7/rjH4e0h+NImDDhg3OfhYECALt346CPJKvmQLLu/8jLaJ/g+x3ANY/OtEh2L4dCK15XFDiDWhuLpP9f4Yo9dHoBh7PfhqdsGQ7Clq5oGtJiRegucylnyWqA2j5xyQI+AuJBAgCB6CgtRUF2o1oaQcgb8B33OpxgI951H6WR0UEYckSEOS1ouBG7RAs9QFw3TwJwKj9DBCNfuwFmDRpkiFYsgQFHNDquA0koKysbN48R/877/yXRgDonz79JiEXBaS3VR6CchtY6jPAPB5nP090A2ew+lWrEMCfAARAEGh/LgryVIF6CJZ6AJj3RNR+nIGWrzL7SUaOnGQSclGwKQ8Ee/cazwaWOIAKl/73oFPtj65a5QoYSaMLluaCYNMmEOzlAOUQLHkAnZwA5f5bt24dfFzlNYCDsBQFKoAJLrcNQFlzWSfMyxCzHwIDpEBSISNFhGDpUhBs2oSCvSgoKSjRABV2/wNG/8svn4NR+9ep7bI/dcqUKQZh6VIUZOiCvLx8MkFXFVBh33nAHED2QwQgJcUJmMKiCXJRkJEhBXyC/Pz8u+AQLLgF+x+AeAO4QqvXBlAJtD8XBBkqgAlIf/7lJQqgzK44IACYNyE6ICXFFfDcc1NMQi4KMlBwHADvvksFJXwCAPT/0Kv/zTffgvj2PycJHDA/FwQZGSA4fhwm4IDLJYAM8KE34C2ZTz/9lNbCBxMgDbR/PgoQcPw4F5B+nKBAAO78EPIG5pxzXPshHv2KYD4KMjDHQbADAXcJQFVFJxMgD/1tHq3fBAwdOtQgzEdAU4YmQACfAAAVtgC84QC8LfJvFhWg9A+VBgZIRUFTkzHBjh075BmUAKB/J68BzH6eFFcAEmh/KgiamgzBDgC8y27DAgYgJwD5I+YPGGHw6H+NZOhQhyAVBQhYqQKoYB+egcVOwACo/frjX9anpLwG+TmNRkhFQEYTCFbCBPn5HLBvH54BBfTvkBCQ4ozWLwnYTwWkkwNWruQT5EvAPjgDAqjo1MHjBPz6U4x+QRCAVAQ0rVQATLCPA/LJl0Sryq7oAPk75K+Y32O+ROIKyM5+5hlTIL4+sNlVQAgA+QAIF9gFVoXdzwug9SuB/myaZ3hUAfZnZQGAHQERhACQLwBXMEAvoz8hgCU7WwUgQR2AAzLYPWgAuCAcvogCqnolOoEg/UKg9MMEAFgZCnFBPgDCBFBQYMlbAHMe5G+YzyGO+uzsJ0h0AvZvQ8CyDC5YDIDlANhCAGH6KKhKBPjcAcjWANJA+k+eVAFEsAwAiwGwHABbBKBfUIDHAApBAWzbxidY5g+4wgVwXkJAtgsABCdPcsE2E7B4MRcsX84FW7YwAQX0utcDAPkPxq3/WRJF8L4KYIJlXBAyALsAcFESAJcBnoUIAQOcpI8AHRAyALvOBuCoRwLpf59PkGUAQgZglwqo6tBegCfeDwjYJQHhAqvqXsh3Id+BfA/yfci3IfdBvkXyLPsDBQjIMgAhd0C4HQA8ADgFgCwA7AdACAAhAIS/GMC7HwSnTnFBFs+2/fv3M0AIACEAhAEQbmfAKQBAf9Z+AIQAAB9JPweE/0+ARVC8GT4uCHPB1nYFUEE2CFbrgkUg2AyCBSDYujXcfjchFZCHJROsXq0LFoFgMwgWgGArCNoTwASrDcEiEGwGwQIuUAEdviBAEwxUAVSwAgQ5ikABhLeCoIA+FbcHAAUdfQBUkK4L+NeC5ABScJ+s54DsUx07gmAFCHIMQbom2JoMQJ/gaZqBA7EeBBTABCtWgCDHEKTrAgrod+8sll9AfoT5IeTXkAcxT4sMVEIBa1UAFWzM4YKFKEjXBVcoAIfAE/CgK4AI1q5FQUcTAIITJ7ggPZ0LKKBqVkBAogkGIqDjavIfF2wEgReA/qO0MhEg8ARr1+IEAFixcSMIFoLgBAjSQUAAlVW9ZgW8CRTBg05AbW0tAlgQwAQLQXACBOlcQL8xqbRNgPcEfoJaAKiCnBwVsJA+CHUB/das0u4X+AwAcD/NiBEqoJZHE1BAjj6BDkhn35xWed8EuuBxmvtlRtBQQa0SbYIcAEhBujEB/fbcrqy8bdZUlh9gfgn5LeZxEQMwYkRtrQE4dAgBLTnGBGnphqCgmD4K7KsBMNUE+ApGuAsOCUALAxDBsWMgQAD2X8Z+RFNpV05NCAgsOHQIBS0tLS0IAEEaCBBQbBezH9NV3jbV4wzcJhAEF0B9fb0QtKDgGALS0kAgAPznhOQMkprAW1CvACIRBAgBAtQT4ADHGXgLnmIZ6wao5+GCCAeICY7xfk1AT4D/sFqcgXMCFIwaNeopmbEkuqBehgIikYhjgjRTUIw/LS+173GZ4AGeUTI6gGTmTFo/c2a9FtJ/+HDEMUGaCfi6LQHkDOby/AbzwAOBBDyG4DAHUEEkAgLsT2uTJ4AAIrjaG6AKRgUBDDh8WAgiHJCjAtrwFiy2JaBy7tykBGO9BQMGKIIICNT+NuUWxF/blZZe7QC4Cx5pcJ1gplLvBlijApjgsuJi5feGlfY9fhNwwSM8DQ3eEwyAOARr1qiANnYLqgD6ZOQzweTJj8g0NFDCWJcJBshogAjpNyZou8zurP3uuDRe6pjg4Ycny+gAElMwQIvWH1mzxhS0FRcU67++L7W/OncM5GERH8GvID/BGAKl/5VXHAB4CKiA0soxToAqmGxMYAq0/hqt/xXHBJ2LTQCZ4KaAgobEE9TU1Kj9hqAt7Qa8A9QXsZBDSCB4ckgwQQ0L9O/cKQRiguvFAWiA0tIxnoIneYYMSQyoqVEBO3dygdqfJg9AeyGTeghSMHjwkzJDhlBCg4+gRgb7YQLZf4MygPZSrmr1EAbL6AASL0CNFtIfiwmB+wHogHhp6TfHvAQZPNiNwAE/JTEFD9HoghgNAmLyADoXeb2cLx4vfeklX8EQKSD5GeQhjNY/SACIgHzmcgM4XtBYbd/kIRjsBvATDCKRE8QEQLsBnC/p1AQKYfz4YYEmeEjt5wLSv3t3DAXKM4D7i1rJs4EhGA8ZNiz4BIMGSUCM9HNBWlrserPfAYhXlwpBY2PjeJlhwyjBA6AJBsnQ3t0IiMWu129A1xc2x+kGjSI6gCTRBIO0xFTB7m52cVHil3YTQc/GRhcCBwwfPtx7gtEkHgLW77h+1xe3x+PugmFCQBGOCUZDtP46OYHr9bu/vJ9scEmjk6ABhv8O8mPMaKegjkQI+rhdv9cbHKoVwfMkc/QzcBWMNgV1PAwQi/Wxi5J5i0e1XX0772aZM2dOshPU1SmAWKzI8fhL8CaXuB3v+bwKoAT/CVRBnZJYrK5bZ69+77f5xG37EkMwJ+gEdUb62B77+77RKa6OwAGzZ89OPMEMEq2+W5H77Zf4rV7KCHOEgBq8ATMgAS8/0ZvdlBEUwOzZ48aNcwpeJJnhAJDLLyo6i7f7kRGqe7oBWF6AvIiZYQhIve/lB3jDY5yeQ0/9DIIKutH1i876LZ9xvoIv4AUTgFdfZLfHm14Z4ZLbg09QNyPWJ1h90Lf9MkJ1z9ux33+CWLeiLgHrg7/xmRKo4W7fCUS73aXIbu+3fsfj1fRDjzuuvVb2j9Ou/5prbmG9XQLXJ/nm93iP6jhD9LiDMK69GwXfuIZU39KFXrldlEx7sgD+j8bqHvBpD5ouNPAXXZIsp/kfMLis3JEVz6YAAAAASUVORK5CYII=]]

for index = 1, #characters do
    local character = characters:sub(index, index)
    alphabet[character] = index - 1
end

local function decode(value)
    local bytes = {}
    local accumulator = 0
    local bits = 0
    for index = 1, #value do
        local character = value:sub(index, index)
        if character == "=" then
            break
        end
        local numeric = alphabet[character]
        if numeric == nil then
            return nil, "embedded color wheel is invalid"
        end
        accumulator = accumulator * 64 + numeric
        bits += 6
        while bits >= 8 do
            bits -= 8
            bytes[#bytes + 1] = string.char(math.floor(accumulator / 2 ^ bits) % 256)
        end
        accumulator %= 2 ^ bits
    end
    return table.concat(bytes)
end

local function result(adapter, ok, value)
    if ok then cache[adapter] = {ok, value} end
    return ok, value
end

local function folder(adapter, target)
    local ok, detail = adapter:Call("makefolder", target)
    if ok then
        return true
    end
    local checked, exists = adapter:Call("isfolder", target)
    if checked and exists == true then
        return true
    end
    return false, detail
end

function ColorWheel.Asset(adapter)
    if type(adapter) ~= "table" or type(adapter.Call) ~= "function" or type(adapter.Asset) ~= "function" then
        return false, "local color wheel asset adapter unavailable"
    end
    local prior = cache[adapter]
    if prior then
        return prior[1], prior[2]
    end
    if type(adapter.Has) == "function" and not adapter:Has("getcustomasset") then
        return result(adapter, false, "local color wheel asset unavailable")
    end
    local png, detail = decode(encoded)
    if not png then
        return result(adapter, false, detail)
    end
    local made, reason = folder(adapter, "Poncho")
    if not made then
        return result(adapter, false, "local color wheel folder unavailable: " .. tostring(reason))
    end
    made, reason = folder(adapter, "Poncho/assets")
    if not made then
        return result(adapter, false, "local color wheel folder unavailable: " .. tostring(reason))
    end
    local written, writeDetail = adapter:Call("writefile", path, png)
    if not written then
        return result(adapter, false, "local color wheel write unavailable: " .. tostring(writeDetail))
    end
    local registered, asset = adapter:Asset(path)
    if not registered then
        return result(adapter, false, "local color wheel asset unavailable: " .. tostring(asset))
    end
    return result(adapter, true, asset)
end

return ColorWheel
