# Índice de calor y riesgo de estrés térmico ocupacional en Costa Rica

Proyecto final del curso PF-0953 Programación en R (II ciclo 2026).

**Autora:** Daniela Moya Víquez

Esta aplicación web interactiva estima el índice de calor diurno de los 84 cantones de Costa Rica (territorio continental) a partir de la climatología mensual de WorldClim y lo clasifica según los niveles de riesgo de la OSHA. Permite identificar en qué meses y en cuáles cantones se concentra el riesgo de estrés térmico para las personas que trabajan al aire libre, un factor asociado a la enfermedad renal crónica de origen no tradicional (ERCnT).

## Enlaces

- **Aplicación (shinyapps.io):** \https://damoya.shinyapps.io/Proyecto_final/
  
- **Repositorio:** https://github.com/dani10movister-bot/proyecto-final

## Estructura

```         
proyecto-final/
├── README.md
├── aplicacion/
│   └── app.R      aplicación shiny (https://damoya.shinyapps.io/Proyecto_final/)
├── index.qmd      documento computacional (segunda entrega)
└── index.html     documento generado por Render (https://dani10movister-bot.github.io/proyecto-final/)
```

## Fuentes de los datos

- Fick, S. E., & Hijmans, R. J. (2017). WorldClim 2: New 1-km spatial resolution climate surfaces for global land areas. *International Journal of Climatology, 37*(12), 4302-4315. <https://doi.org/10.1002/joc.5086>. Datos mensuales de temperatura máxima, temperatura mínima y presión de vapor (1970-2000), promediados por cantón: <https://github.com/dani10movister-bot/tarea-03>.
- Instituto Geográfico Nacional. (s. f.). *Límites cantonales y provinciales de Costa Rica* \[Conjunto de datos geoespaciales\]. Sistema Nacional de Información Territorial. <https://www.snitcr.go.cr/>. Tomados del repositorio del curso.

## Declaración de uso de asistentes de IA

- **Claude (Anthropic):**explicación de mensajes de error, apoyo en el desarrollo del código y formato APA 7 de las referencias, corrección de errores en la tarea 3. La autora revisó y probó el código, verificó los resultados de la aplicación.
