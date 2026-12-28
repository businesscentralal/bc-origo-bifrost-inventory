namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Foundation.UOM;
using Microsoft.Inventory.Item;
using Microsoft.Pricing.PriceList;

/// <summary>Test caller for #392 who maintains price lists and has no right to the feature status table.</summary>
permissionset 97924 "Inv Price List User"
{
    Assignable = true;
    Caption = 'Inventory price list user', MaxLength = 30;
    Permissions =
        tabledata "Item" = R,
        tabledata "Item Unit of Measure" = R,
        tabledata "Price List Header" = RIMD,
        tabledata "Price List Line" = RIMD,
        tabledata "Unit of Measure" = R;
}
