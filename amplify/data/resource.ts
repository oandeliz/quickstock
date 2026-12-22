import { type ClientSchema, a, defineData } from '@aws-amplify/backend';

const schema = a.schema({
  Product: a
    .model({
      id: a.id().required(),
      storeId: a.string().default('store_default'),
      title: a.string().required(),
      category: a.string().default('General'),
      description: a.string(),
      variantLabel: a.string(),
      price: a.float().required(),
      stockCount: a.integer().required(),
      isCustomizable: a.boolean().default(false),
      variants: a.hasMany('ProductVariant', 'productId'),
      customizationZones: a.hasMany('CustomizationZone', 'productId'),
    })
    .authorization((allow) => [
      allow.guest().to(['read']),
      allow.authenticated(),
    ]),

  ProductVariant: a
    .model({
      id: a.id().required(),
      productId: a.id().required(),
      product: a.belongsTo('Product', 'productId'),
      optionValue: a.string().required(),
      stockCount: a.integer().required(),
      minThreshold: a.integer().default(5),
      sku: a.string().required(),
    })
    .authorization((allow) => [
      allow.guest().to(['read']),
      allow.authenticated(),
    ]),

  CustomizationZone: a
    .model({
      id: a.id().required(),
      productId: a.id().required(),
      product: a.belongsTo('Product', 'productId'),
      zoneName: a.string().required(),
      helperText: a.string(),
      previewImageUrl: a.string(),
      displayOrder: a.integer().default(0),
      allowText: a.boolean().default(true),
      allowImage: a.boolean().default(false),
      allowColor: a.boolean().default(false),
      maxTextLength: a.integer(),
      extraPrice: a.float().default(0.0),
      isRequired: a.boolean().default(false),
    })
    .authorization((allow) => [
      allow.guest().to(['read']),
      allow.authenticated(),
    ]),

  Order: a
    .model({
      id: a.id().required(),
      customerId: a.string().required(),
      status: a.string().required(),
      deliveryToken: a.string().required(),
      totalAmount: a.float().required(),
      items: a.hasMany('OrderItem', 'orderId'),
    })
    .authorization((allow) => [allow.authenticated()]),

  OrderItem: a
    .model({
      id: a.id().required(),
      orderId: a.id().required(),
      order: a.belongsTo('Order', 'orderId'),
      productId: a.string().required(),
      variantId: a.string(),
      optionValue: a.string(),
      productTitle: a.string().required(),
      unitPrice: a.float().required(),
      quantity: a.integer().required(),
      customizationsJson: a.string(),
    })
    .authorization((allow) => [allow.authenticated()]),

  StoreProfile: a
    .model({
      id: a.id().required(),
      ownerEmail: a.string().required(),
      ownerName: a.string(),
      ownerPhone: a.string(),
      storeName: a.string(),
      storeTagline: a.string(),
      businessAddress: a.string(),
      currencySymbol: a.string().default('$'),
    })
    .authorization((allow) => [
      allow.guest().to(['read']),
      allow.authenticated(),
    ]),
});

export type Schema = ClientSchema<typeof schema>;

export const data = defineData({
  schema,
  authorizationModes: {
    defaultAuthorizationMode: 'identityPool',
  },
});
