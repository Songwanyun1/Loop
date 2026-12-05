class_name HotelCraftingCard
extends PanelContainer

## 可复用物品图卡；从物品资源取图，不按配方ID分支。
const UNKNOWN = preload("res://Art/UI/Crafting/unknown.svg")
var picture: TextureRect
var caption: Label
var quantity: Label

static func item_texture(definition: HotelItemDefinition, large: bool = false) -> Texture2D:
	if definition == null:
		return UNKNOWN
	if large and definition.preview_texture != null:
		return definition.preview_texture
	if definition.icon_texture != null:
		return definition.icon_texture
	if definition.preview_texture != null:
		return definition.preview_texture
	return UNKNOWN

func display_item(definition: HotelItemDefinition, count_text: String, enough: bool, product: bool = false) -> void:
	picture = %Picture
	caption = %Caption
	quantity = %Quantity
	theme_type_variation = "ProductCard" if product else ""
	picture.texture = item_texture(definition, product)
	caption.text = definition.display_name
	quantity.text = count_text
	quantity.add_theme_color_override("font_color", get_theme_color("product" if product else ("success" if enough else "failure"), "Feedback"))
	tooltip_text = definition.display_name + "
" + definition.description
