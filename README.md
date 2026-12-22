# Azure Chrome Desktop

פרויקט חדש ונפרד להפעלת **Google Chrome בחלון Desktop אמיתי**, הנשלט דרך ממשק דפדפן.

## הארכיטקטורה

- **Azure Cloud Shell** משמש לניהול המשאבים, לא להרצת שולחן העבודה עצמו.
- `deploy.sh` יוצר Ubuntu VM ב-Azure ומתקין Docker.
- במכונה רץ `lscr.io/linuxserver/chrome` — Chrome רשמי בתוך סביבת Desktop מבוססת Selkies.
- ממשק ה-Desktop אינו פתוח ישירות לאינטרנט. הוא נגיש דרך מנהרת SSH בלבד.
- פרופיל Chrome נשמר בדיסק ה-VM תחת `/srv/chrome-desktop/config`.

## למה VM ולא Cloud Shell?

Cloud Shell מיועד לניהול אינטראקטיבי, לא כמחשב Desktop קבוע: הוא מסתיים אחרי 20 דקות ללא פעילות ואינו מאפשר `sudo`. לכן Cloud Shell רק מקים ומנהל VM נפרדת, שעליה ה-Desktop נשאר פעיל. [מגבלות Cloud Shell](https://learn.microsoft.com/en-us/azure/cloud-shell/limitations).

## דרישות

1. Azure Subscription עם הרשאה ליצור Resource Group, רשת ו-Virtual Machine.
2. Azure Cloud Shell במצב Bash, עם `az` מחובר לחשבון.
3. אחסון מתמיד של Cloud Shell, כדי שקובצי החיבור והגישה יישמרו ב-`$HOME`.

## התקנה ראשונית

ב-Azure Cloud Shell:

```bash
git clone https://github.com/MEIRMEIR513/100.git
cd 100
chmod +x ./*.sh
LOCATION=eastus ./deploy.sh
```

אפשר לבחור אזור אחר על ידי שינוי `LOCATION`. ברירת המחדל היא `eastus`.

הסקריפט מציג את פרטי המכונה והעלות האפשרית ומבקש אישור לפני יצירת משאבים. ברירת המחדל היא VM מסוג `Standard_B2ms` (2 vCPU ו-8GB RAM). המחיר תלוי באזור, במנוי ובמשך ההפעלה; Azure גובה תשלום כל עוד המשאבים קיימים, גם כאשר הדפדפן אינו בשימוש.

## התחברות ל-Desktop

אחרי שההתקנה הסתיימה:

1. הרץ ב-Cloud Shell:

   ```bash
   ./connect.sh
   ```

2. בזמן שמנהרת SSH פועלת, פתח בתפריט Cloud Shell את **Web Preview → Open port 3000**.
3. בדפדפן שייפתח, התחבר עם שם המשתמש והסיסמה שנוצרו. אפשר להציג אותם שוב באמצעות:

   ```bash
   ./credentials.sh
   ```

`connect.sh` נשאר פועל בטרמינל כל עוד החיבור פתוח. לעצירת המנהרה: `Ctrl+C`. ה-VM והדפדפן ימשיכו לפעול.

אם כתובת היציאה של Cloud Shell השתנתה, `connect.sh` מעדכן את כלל ה-NSG כך שפורט SSH יהיה פתוח רק לכתובת הנוכחית.

## פקודות ניהול

| פקודה | פעולה |
|---|---|
| `./status.sh` | מצב VM וכתובת IP |
| `./start.sh` | הפעלת VM לאחר כיבוי |
| `./stop.sh` | כיבוי VM והפסקת חיוב compute |
| `./connect.sh` | פתיחת מנהרת SSH |
| `./credentials.sh` | הצגת פרטי הכניסה ל-Desktop |
| `./destroy.sh` | מחיקת קבוצת המשאבים והפסקת החיוב |

## עלויות וכיבוי

כשמסיימים, הרץ `./stop.sh` כדי לבצע Deallocate ל-VM ולהפסיק את חיוב המחשוב. הדיסק וה-IP הציבורי עשויים להמשיך להיות מחויבים. `./start.sh` מפעיל אותה מחדש; פרופיל Chrome נשמר בדיסק. למחיקה מלאה ולהפסקת חיובי המשאבים, השתמש ב-`./destroy.sh`.

## אבטחה

- פורט ה-Desktop (3000) אינו פתוח ב-Azure NSG ואינו חשוף ישירות לאינטרנט.
- פורט SSH (22) מוגבל לכתובת היציאה של Cloud Shell בזמן ההתקנה; `connect.sh` מעדכן אותה בעת הצורך.
- ממשק ה-Desktop דורש גם שם משתמש וסיסמה אקראית.
- אין להוסיף את קובצי ההגדרות המקומיים, הסיסמה או מפתח SSH ל-Git.
- תמונת LinuxServer כוללת מסוף בתוך ה-Desktop. יש לשמור את הגישה לממשק פרטית, ולא לחשוף את פורט 3000/3001 לציבור.

## הערה על אימות אתרים

זהו Chrome גרפי שהמשתמש שולט בו באמצעות Desktop, ולא דרך ממשק השליטה ב-Chrome שנבנה בפרויקט הישן. עם זאת, היציאה לאינטרנט עדיין מגיעה מכתובת IP של Azure. אם אתר דוחה כתובות IP של מרכזי נתונים או את סביבת הענן עצמה, גם הפרויקט הזה לא בהכרח יפתור זאת. אין הבטחה שאתר מסוים יאשר את האימות שלו.

## מקורות

- [LinuxServer Chrome — התקנה, פורטים ואבטחה](https://docs.linuxserver.io/images/docker-chrome/)
- [Azure Cloud Shell — מגבלות](https://learn.microsoft.com/en-us/azure/cloud-shell/limitations)
- [Azure VM Run Command](https://learn.microsoft.com/en-us/azure/virtual-machines/linux/run-command)
