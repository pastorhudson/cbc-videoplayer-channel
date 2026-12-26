sub init()
    m.art = m.top.findNode("art")
    m.caption = m.top.findNode("caption")
    m.caption.font.size = 21
    m.runtime = m.top.findNode("runtime")
    m.border = m.top.findNode("border")
end sub

sub renderCard()
    item = m.top.itemContent
    if item = invalid then return
    m.art.uri = item.hdPosterUrl
    m.caption.text = item.title
    m.runtime.text = item.shortDescriptionLine1
end sub

sub updateBorder()
    m.border.visible = m.top.itemHasFocus
end sub
