# The two themes of the application: a dark one, of roasted malt, and a light one, of pale malt. The accent is
# the green of hops, not an amber: amber, copper and brown are the colors of the beers, which the cards, the table
# and the glass show, so nothing else on the screen should be mistaken for one.
#
# Made with `with_theme`, by the names of the fields: the order of the fields of a `Theme` is not part of
# Strata's interface.

"The dark theme: roasted malt, cream and hop green."
const APP_DARK = with_theme(dark_theme();
    bg = rgba(15, 11, 9),
    surface = rgba(58, 47, 39),
    surface_alt = rgba(29, 23, 19),
    border = rgba(116, 99, 84),
    border_focus = rgba(168, 208, 128),
    accent = rgba(82, 128, 52),
    accent_hover = rgba(96, 146, 62),
    accent_active = rgba(64, 104, 40),
    accent_alt = rgba(56, 116, 122),
    accent_alt_hover = rgba(70, 136, 142),
    accent_alt_active = rgba(44, 94, 100),
    text = rgba(247, 240, 229),
    text_muted = rgba(184, 170, 154),
    success = rgba(112, 204, 136),
    warning = rgba(242, 186, 72),
    danger = rgba(244, 124, 106))

"The light theme: pale malt, dark brown and hop green."
const APP_LIGHT = with_theme(light_theme();
    bg = rgba(247, 242, 232),
    surface = rgba(255, 253, 248),
    surface_alt = rgba(239, 231, 216),
    border = rgba(196, 180, 156),
    border_focus = rgba(74, 122, 46),
    accent = rgba(66, 112, 42),
    accent_hover = rgba(80, 130, 52),
    accent_active = rgba(50, 90, 32),
    accent_alt = rgba(38, 100, 108),
    accent_alt_hover = rgba(50, 118, 126),
    accent_alt_active = rgba(28, 80, 88),
    text = rgba(46, 34, 26),
    text_muted = rgba(104, 88, 74),
    success = rgba(24, 112, 62),
    warning = rgba(176, 106, 0),
    danger = rgba(182, 46, 36))

"The theme the application is drawn with."
app_theme(st::AppState)::Theme = st.light ? APP_LIGHT : APP_DARK

"Draws the application with the light theme (or the dark one) from the next frame on."
function set_light!(st::AppState, light::Bool)::Nothing
    st.light == light && return nothing
    st.light = light
    rebuild_table!(st)          # its cells keep their colors
    return nothing
end

"`a` with the fraction `n`/8 of `b` in it."
function mix(a::ColorRGBA, b::ColorRGBA, n::Int)::ColorRGBA
    part(x, y) = (Int(x) * (8 - n) + Int(y) * n) ÷ 8
    return rgba(part(color_r(a), color_r(b)), part(color_g(a), color_g(b)), part(color_b(a), color_b(b)))
end

"""
The color `c` of a beer for text on the surfaces of `th`: `c` itself if it can be read there, else with as much of
the color of the text as it takes (a stout on the dark theme, a pale lager on the light one).
"""
function readable(c::ColorRGBA, th::Theme)::ColorRGBA
    for n in 0:7
        m = mix(c, th.text, n)
        wcag_contrast_ratio(m, th.surface) >= 4.5f0 && return m
    end
    return th.text
end
