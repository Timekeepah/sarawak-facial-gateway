const zone = "Asia/Kuching";
const day = new Intl.DateTimeFormat("en-CA", { timeZone: zone });
const currency = new Intl.NumberFormat("en-MY", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
export const dateKey = (date: Date | string) => day.format(new Date(date));
export const money = (sen: number) => "RM " + currency.format(sen / 100);
export const dateLabel = (value: string, style: "short" | "medium" | "full" = "medium") =>
  new Date(value).toLocaleDateString("en-GB", {
    timeZone: zone,
    ...(style === "short" ? { day: "numeric", month: "short" } : { dateStyle: style }),
  });
export const timeLabel = (value: string) =>
  new Date(value).toLocaleTimeString("en-US", { timeZone: zone, hour: "numeric", minute: "2-digit" });

const clock = new Intl.DateTimeFormat("en-GB", {
  timeZone: zone, hourCycle: "h23", hour: "2-digit", minute: "2-digit",
  second: "2-digit", fractionalSecondDigits: 3,
});

export const kuchingTimestamp = (value: string) =>
  dateKey(value) + "T" + clock.format(new Date(value)) + "+08:00";
