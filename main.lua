local InfoMessage = require("ui/widget/infomessage")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local DoubleSpinWidget = require("ui/widget/doublespinwidget")
local DictQuickLookup = require("ui/widget/dictquicklookup")
local Menu = require("ui/widget/menu") -- Adjust path if necessary
local _ = require("gettext")
local InputDialog = require("ui/widget/inputdialog")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local Dispatcher = require("dispatcher")  -- luacheck:ignore
local CreDocument = require("document/credocument")
local DataStorage = require("datastorage")
local DocSettings = require("docsettings")


local FantasyDictWidget = WidgetContainer:extend{
    name = "fantasydict_widget",
    --Should be changeable in settings
    glossary_initialized =false,
    glossary_start = nil,
    --if glossary_end nil then glossary goes to end
    --assume inclusive 
    glossary_end =nil,


    --not yet impleented
    --only use if pdf or someother unreflowable widget
    glossary_start_page = nil,
    --if glossary_end nil then glossary goes to end
    --assume inclusive 
    glossary_end_page =nil,

    case_insensitive=true,
    max_hits=8192,
    nb_context_words=5,
    use_regex=false,

    is_doc_only = true,
    fantasy_view_is_open=false,
    --TODO maybe add variables ie is there pronounciation etc. 

}
--TODO need init function, add glossrary page values, 
function FantasyDictWidget:onDispatcherRegisterActions()
    Dispatcher:registerAction("FantasyDict_action", {category="none", event="FantasyDict", title=_("Fantasy Dictionary"), general=true,})
end

function FantasyDictWidget:init()
    --instead check if there is a set glossary
    if not self.document or self.document.provider~="crengine" then 
        self.is_enabled=false
        return
    end
    --determine how to use this

    self:onDispatcherRegisterActions()
    self.ui.menu:registerToMainMenu(self)
    if self.ui.highlight then
		self:addToHighlightDialog()
	end

    logger.info("asdFhuh")
    local settings= DataStorage:getSettingsDir()
    self.docsettings = DocSettings:open(settings or "./settings")
    logger.info("ITs it working???")


end 

function FantasyDictWidget:onReaderReady()
    

    self.is_enabled=self.docsettings:readSetting("fantasydict_enabled") or true
    logger.info("FUCKK NOOO!!?")
    self:registerDictButtons()

    if self.docsettings:has("fantasydict_glossary_start") then 
        logger.info("asdFhuh")
        self.glossary_start=self.docsettings:readSetting("fantasydict_glossary_start")
        logger.info("Fhuh")
        self.glossary_end=self.docsettings:readSetting("fantasydict_glossary_end")
        logger.info("Ffuckkks?")
        self.glossary_initialized=true

    else
        logger.info("Fbithc ashhh hoe?")

        --attempts to create a glossary
        if self:createGlossary() then 
            logger.info("Fbithc ashhh hoe?")

            self.docsettings:saveSetting("fantasydict_glossary_start",self.glossary_start)
            self.docsettings:saveSetting("fantasydict_glossary_end",self.glossary_end)
            self.glossary_initialized=true
        else
            logger.info("Nohing worked btichhh")
            self.glossary_initialized=false
            self.is_enabled=false
        end
    end
end

function FantasyDictWidget:addToMainMenu(menu_items)
    menu_items.fantasydict_widget_settings={
        text = ("Fantasy Dictionary Settings"), 
        sorting_hint = "search_settings",
        --keep_menu_open = true,
        
        sub_item_table={
            {
                text = _("Enabled"),
                checked_func = function()
                    return self.is_enabled
                end,
                enabled_func = function ()
                    return self.glossary_initialized
                end,
                callback = function()
                    self:onToggleEnabled() -- no notification
                end,
            },
            {
                text = _("Edit Glossary"),
                help_text=_("XXXX "),
                sub_item_table = {
                    {
                        text = _("Enter Glossary Page Number(s)"),
                        callback = function()
                            --error somewhere here
                            logger.info(self.document:getPageCount(),"fucking fuckers pagecount")
                            local gloss_pages=DoubleSpinWidget:new{
                                title_text=_("Choose Pages"),
                                info_text=_([[If Glossary End Page is less than Start Page it will be assumed glossary goes to the end]]),
                                left_text=_("Glossary Start Page"),
                                left_value=self.glossary_start and self.document:getPageFromXPointer(self.glossary_start) or 0,
                                left_min=0,
                                left_max=self.document:getPageCount(),
                                right_text=_("Glossary End Page"),
                                right_value=self.glossary_end and self.document:getPageFromXPointer(self.glossary_end) or 0,
                                right_min=0,
                                right_max=self.document:getPageCount(),
                                callback=function(lefty, righty)
                                    --error running the following code ughhhhh
                                    logger.info('working??????',lefty,righty)
                                    local left=self.document:getPageXPointer(lefty)

                                    local right=self.document:getPageXPointer(righty)

                                    self.docsettings:saveSetting("fantasydict_glossary_start",left)
                                    self.glossary_start=left
                                    if right>left then 
                                        self.docsettings:saveSetting("fantasydict_glossary_end",right)
                                        self.glossary_end=right
                                
                                    end
                                    self.glossary_initialized=true
                                    UIManager:show(InfoMessage:new{
                                        text = _("Successfully edited Glossary"),
                                    })  
                                end,
                            }
                            UIManager:show(gloss_pages)
                        end,
                    },
                    {
                        text = _("Glossary's Table of Contents Name"),
                        keep_menu_open=true,
                        callback = function()
                            local toc=self.document:getToc()
                            local item_table={}
                            for i,j in ipairs(toc) do
                                item_table[i]={title=j.title, text=j.title, xpointer=j.xpointer, page=j.page, mandatory=j.page, idx=i}
                            end
                            
                            local glossary_menu=Menu:new{
                                title= _("Select Chapter"),
                                is_popout=true,
                                items_per_page=10,
                                item_table= item_table,

                                onMenuChoice = function (menu_instance,item)
                                    logger.info("fuckity fuck fuck fuck",item)
                                    self.glossary_start=item.xpointer
                                    self.docsettings:saveSetting("fantasydict_glossary_start",self.glossary_start)
                                    if item.idx<#toc then
                                        self.glossary_end=toc[item.idx+1].xpointer
                                        self.docsettings:saveSetting("fantasydict_glossary_end",self.glossary_end)
                                    end 
                                    self.glossary_initialized=true
                                    menu_instance:onCloseAllMenus()
                                    UIManager:show(InfoMessage:new{
                                        text = _("Successfully imported Glossary as "..item.title),
                                    })                                    
                                end,
                                
                                --Maybe use onMenuHold to do a preview of the chapter... as in readersearch

                            }
                            UIManager:show(glossary_menu)
                            
                        end,
                    },

                    {
                        --XXX change wording sounds odd
                        text = _("Automatically Input Glossary"),
                        keep_menu_open = true,
                        callback = function()
                            local temp,glos=self:createGlossary()
                            if temp then
                                UIManager:show(InfoMessage:new{
                                    text = _("Successfully imported Glossary as "..glos),
                                })
                                self.glossary_initialized=true
                            end
                        end,
                    },
                }
            },
            {
                text = _("Go To Glossary"),
                enabled_func = function()
                    return self.glossary_initialized
                end,
                keep_menu_open = false,
                callback = function()

                    self:goToGlossary()
                    
                end,
            },


        }
    }
    menu_items.fantasydict_widget={
        text =_("Fantasy Dictionary Lookup"),
        sorting_hint = "search",
        enabled_func= function() return self.is_enabled end,
        callback = function() self:onShowFantasyDictLookup() end,
    }
end


function FantasyDictWidget:onShowFantasyDictLookup()
    buttons={}
    table.insert(buttons,{
        {
            text = _("Cancel"),
            id = "close",
            callback = function()
                UIManager:close(self.fantasydict_lookup_dialog)
            end,
        },
        {
            text = _("Search dictionary"),
            callback = function()
                if self.fantasydict_lookup_dialog:getInputText() == "" then return end
                UIManager:close(self.fantasydict_lookup_dialog)
                -- Trust that input text does not need any cleaning (allows querying for "-suffix")
                self:onLookupWord(self.fantasydict_lookup_dialog:getInputText(), true)
            end,
        }
    })
    self.fantasydict_lookup_dialog=InputDialog:new{
        title = _("Enter a word or phrase to look up"),
        input = "",
        input_type= "text",
        buttons=buttons,
    }
    UIManager:show(self.fantasydict_lookup_dialog)
    self.fantasydict_lookup_dialog:onShowKeyboard()
    return true
end

function FantasyDictWidget:cleanSelection(text, is_sane)
    text=text:match("^%s*(.-)%s*$")

    if is_sane then 

    end 

    return text
end

--maybe need some more stuff who knowss
--maybe add highlight feature 
function FantasyDictWidget:onLookupWord(word, is_sane)
    --again borrowed from readerdictioanry.lua
    -- escape quotes and other funny characters in word
    word = self:cleanSelection(word, is_sane)
    logger.info("dict lookup word:", word)

    local Trapper = require("ui/trapper")
    local info = InfoMessage:new{ text = _("Searching… (tap to cancel)") }
    
    UIManager:show(info)
    UIManager:forceRePaint()
    local completed, res = Trapper:dismissableRunInSubprocess(function()
        return self:findWord(word)end,info)
    if not completed then return end
    UIManager:close(info)
    
    if res and #res>0 then 
        item_table={}
        self.dict_view=DictQuickLookup:new{
            ui=self.ui,
            is_wiki=false,
            word=word,
            results=res,
            dict_close_callback= function () 
                UIManager:close(self.dict_view) 
                self.fantasy_view_is_open=false
            end,
        }
        
        UIManager:show(self.dict_view)
        self.fantasy_view_is_open=true
    else 
        UIManager:show(InfoMessage:new{ text = _("No results in the document") })
    end
end

function FantasyDictWidget:findWord(patterny, regex)
    --\u2019 vs \u0027 
    logger.info("working?asd??")

    logger.info("working???")
    local results= {}
     -- Returns 1 if XPointers are ordered (if xp2 is after xp1), -1 if not, 0 if same
    -- Returns nil if any of XPointers are invalid
    local set={}
    local patterns={patterny}
    local last_space=0
    while true do
        local cur_space=patterny:find(' ', last_space+1)
        if not cur_space then break end
        last_space=cur_space
        table.insert(patterns, patterny:sub(last_space+1)..', '..patterny:sub(1,last_space-1))
    end
    logger.info(patterns)
    for _,pattern in ipairs(patterns) do
        local res= self.ui.document:findAllText(pattern, self.case_insensitive, self.nb_context_words, self.max_hits, regex and regex or self.use_regex)
        if res then 
            logger.info(#res, "number of calc results")
            for ind,val in ipairs(res) do
                local i=self.ui.document:compareXPointers(self.glossary_start, val.start)
                local j= self.glossary_end and self.ui.document:compareXPointers(val["end"] ,self.glossary_end) or 1

                if i and j and i+j==2 then

                    val.html=self.document:getHTMLFromXPointer(val.start, 0x1001, true):gsub(0xAD,""):gsub("\194\173", ""):gsub("\u{00ad}", "")
                    if not set[val.html] and val.html:match('<span class=\"bold\"') then 

                        set[val.html]=true
                        local _, span_text, rest_of_sentence = val.html:match('<span class="(.-)">(.-)</span>(.-)<')
                        val.word=span_text:gsub("<[^>]->", "")

                        --gets everything after p[#] in xpointer
                        val.definition=self.ui.document:getTextFromXPointer(val.start:match("(.*p%[%d+%])"))
                        if val.word:lower():match(pattern:lower()) then 
                            val.importance=1
                        end
                
                        --used gemini for the gmatch cause who could come up with this
                        for span_class, span_text, rest_of_sentence in val.html:sub(35):gmatch('<span class="(.-)">(.-)</span>*([^%.]+%.)') do                            
                            if val.importance==1 then
                                break
                            elseif span_text:gsub("<[^>]->", "")=="See also" and rest_of_sentence:lower():match(pattern:lower()) then
                                val.importance=2
                                break
                            elseif span_text:gsub("<[^>]->", "")=="See" and rest_of_sentence:lower():match(pattern:lower()) then
                                val.importance=3
                                break
                            else
                                val.importance=4
                            end
                        end
                        val.idx=ind
                        val.lang="en"
                        val.importance=val.importance or 4
                        val.texty=val.start:match("(.*%[%d+%])").." xx  "..val.start:match("(.*p%[%d+%])")
                        val.texty1=self.ui.document:getTextFromXPointer(val.start:match("(.*%[%d+%])"))
                        val.dict="Fantasy Dictionary"
                        table.insert(results,val) 
                        
                    end
                end
            end
        end
    end 
    sort_func=function (a,b)
        if a.importance==b.importance then 
            return a.idx<b.idx
        else
            return a.importance<b.importance
        end
    end
    table.sort(results, sort_func)
    logger.info(results)
    --order to have 
    --in span bold, 1
    --in see also, 2
    --in see, 3
    --else, 4
    return results
end


function FantasyDictWidget:createGlossary()
    if not self.is_enabled then return false,"" end

    local toc=self.document:getToc()
    for key, value in ipairs(toc) do 
        --update for other words other than glossary.
        --allows for setitngs to update this as well. 
        if string.lower(value.title)=="glossary" then
            self.glossary_start=value.xpointer
            if key<#toc then
                self.glossary_end=toc[key+1].xpointer
            
            end 
            logger.info("ITS WORKING ITS WORKING",self.glossary_start, self.glossary_end )
            return true, value.title
        end
    end
    --XXXneeds to be tested
    UIManager:show(InfoMessage:new{
                text = _("Unable to automatically create glossary, please manually edit in search settings."),
            })
    return false,""
end    

function FantasyDictWidget:onToggleEnabled()
    if not self.is_enabled and not self.glossary_initialized then
        UIManager:show(InfoMessage:new{
            text = _("Please ensure glossary is created"),
        })
    else 
        self.is_enabled= not self.is_enabled
        self.docsettings:saveSetting("fantasydict_enabled", self.is_enabled)
    end
end

function FantasyDictWidget:goToGlossary(xpointer)
    if not self.is_enabled or self.glossary_start==nil then return end
    local pointer = xpointer or self.glossary_start
    logger.info("pointer????", pointer)

    if self.ui.rolling then 
        self.ui.link:addCurrentLocationToStack()
        self.ui.rolling:onGotoXPointer(pointer,pointer)
        --maybe use this to highlight in the future
        --        self.ui.document:getTextFromXPointers(item.start, item["end"], true) -- highlight
        
    else
        --if paging for future if we are using pdflike docs
    end
    return
end


function FantasyDictWidget:addToHighlightDialog()
    self.ui.highlight:addToHighlightDialog("11_fantasy_dict", function(this)
        return {
            text=_("Fantasy Dictionary"),
            enabled = self.is_enabled,
            callback = function()
                self:onLookupWord(this.selected_text.text, true)
                this:onClose(true)
            end,
        }
    end)
end


function FantasyDictWidget:registerDictButtons()
    logger.info("helpppp\n\n Im going insaennne")
    if not self.ui or not self.ui.dictionary or not self.is_enabled then return end
    logger.info("helpppp\n\n Im going insaennne twicee")

    self.ui.dictionary:addToDictButtons({
        id= "fantasy_dict",
        menu_text = _("Fantasy Dictionary"),
        text= _("Search/Go To Fantasy Dictionary"),


        insert_first = true,
        font_bold = false,
        

        callback = function(dict_popup)
            local button = dict_popup.button_table.button_by_id["fantasy_dict"]
            if not button then return end
            local keys={}
            for i,_ in pairs(dict_popup) do
                table.insert(keys, i)
            end
            logger.info("the fuckking kets \n\n",keys)
            logger.info(dict_popup.dictionary, 'fuckking1',dict_popup.displaydictname, 'fuckking2', dict_popup.dict_index, 'fuckking4','\n\n', dict_popup.results, 'fuckking5')
            if dict_popup.displaydictname=="Fantasy Dictionary" then 


                dict_popup:onClose(true)
                self:goToGlossary(dict_popup.results[dict_popup.dict_index].start)
                UIManager:close(self.dict_view) 
                
            else
                
                self:onLookupWord(dict_popup.word,true)
                dict_popup:onClose(true)
                logger.info("the fuckking kets \n\n",keys)
                logger.info(dict_popup.dictionary, 'fuckking1',dict_popup.displaydictname, 'fuckking2', dict_popup.dict_index, 'fuckking4','\n\n', dict_popup.results, 'fuckking5')
            end
        end,
    })
end




return FantasyDictWidget